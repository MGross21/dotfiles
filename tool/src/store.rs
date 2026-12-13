use std::collections::{HashMap, HashSet};
use std::fs;
use std::io::Read;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;
use std::time::Instant;

use anyhow::{Context, Result, bail, ensure};

use crate::NIX_STORE;
use crate::nar::{HashingReader, Unpacker, make_readonly, remove_tree};
use crate::narinfo::{NarInfo, TrustedKey};
use crate::nixbase32;

pub struct Store {
    pub root: PathBuf,
    root_str: String,
}

impl Store {
    pub fn open(root: &str) -> Result<Self> {
        ensure!(
            root.len() == NIX_STORE.len() && root.starts_with('/'),
            "store must be an absolute path of exactly {} bytes (like {NIX_STORE}), got {root:?}",
            NIX_STORE.len()
        );
        fs::create_dir_all(Path::new(root).join(".optstore/refs")).with_context(|| {
            format!("creating {root} (needs: sudo mkdir {root} && sudo chown $USER {root})")
        })?;
        Ok(Self {
            root: root.into(),
            root_str: root.into(),
        })
    }

    pub fn base(&self, arg: &str) -> Result<String> {
        let rest = arg
            .strip_prefix(&format!("{NIX_STORE}/"))
            .or_else(|| arg.strip_prefix(&format!("{}/", self.root_str)))
            .unwrap_or(arg);
        let base = rest.split('/').next().unwrap_or_default();
        ensure!(
            base.len() > 33 && base.as_bytes()[32] == b'-',
            "not a store path: {arg}"
        );
        Ok(base.to_owned())
    }

    pub fn path(&self, base: &str) -> PathBuf {
        self.root.join(base)
    }

    fn meta(&self, base: &str) -> PathBuf {
        self.root.join(".optstore/refs").join(base)
    }

    pub fn present(&self, base: &str) -> bool {
        self.meta(base).exists() && fs::symlink_metadata(self.path(base)).is_ok()
    }

    pub fn refs(&self, base: &str) -> Result<Vec<String>> {
        Ok(fs::read_to_string(self.meta(base))?
            .lines()
            .map(str::to_owned)
            .collect())
    }

    pub fn rewrite(&self, s: &str) -> String {
        s.replace(NIX_STORE, &self.root_str)
    }

    pub fn put_generated(
        &self,
        base: &str,
        destination: &str,
        text: &str,
        executable: bool,
    ) -> Result<bool> {
        if self.present(base) {
            return Ok(false);
        }
        let tmp = self.root.join(format!(".tmp-{base}"));
        if fs::symlink_metadata(&tmp).is_ok() {
            remove_tree(&tmp)?;
        }
        let file = if destination.is_empty() {
            tmp.clone()
        } else {
            let f = tmp.join(destination.trim_start_matches('/'));
            fs::create_dir_all(f.parent().context("destination parent")?)?;
            f
        };
        fs::write(&file, self.rewrite(text))?;
        fs::set_permissions(
            &file,
            fs::Permissions::from_mode(if executable { 0o755 } else { 0o644 }),
        )?;
        make_readonly(&tmp)?;
        let refs: Vec<String> = scan_refs(text).into_iter().filter(|r| r != base).collect();
        fs::write(self.meta(base), refs.join("\n"))?;
        fs::rename(&tmp, self.path(base))?;
        Ok(true)
    }

    pub fn closure(&self, roots: &[String]) -> Result<HashSet<String>> {
        let mut seen: HashSet<String> = HashSet::new();
        let mut stack: Vec<String> = roots.to_vec();
        while let Some(b) = stack.pop() {
            if seen.insert(b.clone()) {
                stack.extend(self.refs(&b)?);
            }
        }
        Ok(seen)
    }

    pub fn gc(&self, live_roots: &[String]) -> Result<(usize, usize)> {
        let live = self.closure(live_roots)?;
        let (mut removed, mut kept) = (0, 0);
        for e in fs::read_dir(&self.root)? {
            let name = e?.file_name().to_string_lossy().into_owned();
            if name.starts_with(".tmp-") {
                remove_tree(&self.root.join(&name))?;
            } else if name.starts_with('.') {
            } else if live.contains(&name) {
                kept += 1;
            } else {
                let _ = fs::remove_file(self.meta(&name));
                remove_tree(&self.path(&name))?;
                removed += 1;
            }
        }
        Ok((removed, kept))
    }
}

pub struct Fetcher<'a> {
    pub store: &'a Store,
    pub caches: Vec<String>,
    pub keys: Vec<TrustedKey>,
    pub jobs: usize,
    agent: ureq::Agent,
}

struct Found {
    cache: String,
    info: NarInfo,
}

impl<'a> Fetcher<'a> {
    pub fn new(store: &'a Store, caches: Vec<String>, keys: Vec<TrustedKey>, jobs: usize) -> Self {
        let tls = ureq::tls::TlsConfig::builder()
            .root_certs(ureq::tls::RootCerts::PlatformVerifier)
            .build();
        let agent = ureq::Agent::config_builder().tls_config(tls).build().into();
        Self {
            store,
            caches,
            keys,
            jobs,
            agent,
        }
    }

    fn narinfo(&self, base: &str) -> Result<Option<Found>> {
        let hash = &base[..32];
        for cache in &self.caches {
            match self.agent.get(format!("{cache}/{hash}.narinfo")).call() {
                Ok(mut resp) => {
                    let info = NarInfo::parse(&resp.body_mut().read_to_string()?)?;
                    ensure!(
                        info.store_path == format!("{NIX_STORE}/{base}"),
                        "{cache}: narinfo is for {}",
                        info.store_path
                    );
                    info.verify(&self.keys)?;
                    return Ok(Some(Found {
                        cache: cache.clone(),
                        info,
                    }));
                }
                Err(ureq::Error::StatusCode(404)) => {}
                Err(e) => return Err(e).with_context(|| format!("{cache}/{hash}.narinfo")),
            }
        }
        Ok(None)
    }

    fn resolve(
        &self,
        roots: &[String],
        keep_going: bool,
    ) -> Result<(Vec<String>, HashMap<String, Found>)> {
        let root_set: HashSet<&String> = roots.iter().collect();
        let mut kept_roots = Vec::new();
        let mut seen: HashSet<String> = HashSet::new();
        let mut missing: HashMap<String, Found> = HashMap::new();
        let mut level: Vec<String> = roots.to_vec();
        while !level.is_empty() {
            level.retain(|b| seen.insert(b.clone()));
            let (local, remote): (Vec<String>, Vec<String>) =
                level.drain(..).partition(|b| self.store.present(b));
            let mut next = Vec::new();
            for b in local {
                if root_set.contains(&b) {
                    kept_roots.push(b.clone());
                }
                next.extend(self.store.refs(&b)?);
            }
            for (b, found) in remote
                .iter()
                .zip(par_map(&remote, self.jobs, |b| self.narinfo(b)))
            {
                match found? {
                    Some(f) => {
                        if root_set.contains(b) {
                            kept_roots.push(b.clone());
                        }
                        next.extend(f.info.references.iter().cloned());
                        missing.insert(b.clone(), f);
                    }
                    None if keep_going && root_set.contains(b) => {
                        eprintln!("skip (not in any cache): {b}");
                    }
                    None => bail!("not in any cache: {b}"),
                }
            }
            level = next;
        }
        Ok((kept_roots, missing))
    }

    pub fn fetch(&self, roots: &[String], keep_going: bool) -> Result<Vec<String>> {
        let t0 = Instant::now();
        let (kept, missing) = self.resolve(roots, keep_going)?;
        let t1 = Instant::now();
        let todo: Vec<(&String, &Found)> = missing.iter().collect();
        let nar_bytes: u64 = todo.iter().map(|(_, f)| f.info.nar_size).sum();
        eprintln!(
            "resolved {} roots in {:.1}s; fetching {} paths ({} MiB unpacked) with {} jobs",
            kept.len(),
            (t1 - t0).as_secs_f64(),
            todo.len(),
            nar_bytes >> 20,
            self.jobs
        );
        let totals = Mutex::new((0u64, 0u64, 0u64));
        for r in par_map(&todo, self.jobs, |(b, f)| {
            let res = self.install(b, f);
            if let Ok((files, patched, signed)) = &res {
                let mut t = totals.lock().unwrap();
                t.0 += files;
                t.1 += patched;
                t.2 += signed;
            }
            res.with_context(|| format!("installing {b}"))
        }) {
            r?;
        }
        let (files, patched, signed) = totals.into_inner().unwrap();
        eprintln!(
            "installed {} paths in {:.1}s: files={files} patched={patched} resigned={signed}",
            todo.len(),
            t1.elapsed().as_secs_f64()
        );
        Ok(kept)
    }

    fn install(&self, base: &str, found: &Found) -> Result<(u64, u64, u64)> {
        let info = &found.info;
        let body = self
            .agent
            .get(format!("{}/{}", found.cache, info.url))
            .call()?
            .into_body()
            .into_reader();
        let decoded: Box<dyn Read> = match info.compression.as_str() {
            "xz" => Box::new(xz2::read::XzDecoder::new(body)),
            "zstd" => Box::new(zstd::Decoder::new(body)?),
            "none" => Box::new(body),
            c => bail!("unsupported compression {c}"),
        };
        let tmp = self.store.root.join(format!(".tmp-{base}"));
        if fs::symlink_metadata(&tmp).is_ok() {
            remove_tree(&tmp)?;
        }
        let result = (|| {
            let mut un = Unpacker::new(HashingReader::new(decoded), &self.store.root_str);
            un.unpack(&tmp)?;
            let (reader, stats) = un.into_inner();
            ensure!(
                reader.count == info.nar_size,
                "nar size {} != {}",
                reader.count,
                info.nar_size
            );
            let got = format!("sha256:{}", nixbase32::encode(&reader.finish()));
            ensure!(
                got == info.nar_hash,
                "nar hash mismatch: {got} != {}",
                info.nar_hash
            );
            codesign(&stats.macho_patched)?;
            make_readonly(&tmp)?;
            fs::write(self.store.meta(base), info.references.join("\n"))?;
            fs::rename(&tmp, self.store.path(base))?;
            Ok((stats.files, stats.patched, stats.macho_patched.len() as u64))
        })();
        if result.is_err() && fs::symlink_metadata(&tmp).is_ok() {
            let _ = remove_tree(&tmp);
        }
        result
    }
}

#[cfg(target_os = "macos")]
fn codesign(files: &[PathBuf]) -> Result<()> {
    use std::process::Command;
    let sign = |extra: &[&str], chunk: &[PathBuf]| {
        Command::new("/usr/bin/codesign")
            .args(["-f", "-s", "-"])
            .args(extra)
            .args(chunk)
            .output()
    };
    for chunk in files.chunks(256) {
        let out = sign(
            &["--preserve-metadata=entitlements,requirements,flags,runtime"],
            chunk,
        )?;
        if out.status.success() {
            continue;
        }
        for f in chunk {
            let out = sign(&[], std::slice::from_ref(f))?;
            ensure!(
                out.status.success(),
                "codesign {}: {}",
                f.display(),
                String::from_utf8_lossy(&out.stderr)
            );
        }
    }
    Ok(())
}

#[cfg(not(target_os = "macos"))]
#[allow(clippy::unnecessary_wraps)]
fn codesign(_files: &[PathBuf]) -> Result<()> {
    Ok(())
}

fn par_map<T: Sync, U: Send>(items: &[T], jobs: usize, f: impl Fn(&T) -> U + Sync) -> Vec<U> {
    let next = AtomicUsize::new(0);
    let out: Mutex<Vec<Option<U>>> = Mutex::new(items.iter().map(|_| None).collect());
    thread::scope(|s| {
        for _ in 0..jobs.clamp(1, items.len().max(1)) {
            s.spawn(|| {
                loop {
                    let i = next.fetch_add(1, Ordering::Relaxed);
                    if i >= items.len() {
                        break;
                    }
                    let u = f(&items[i]);
                    out.lock().unwrap()[i] = Some(u);
                }
            });
        }
    });
    out.into_inner()
        .unwrap()
        .into_iter()
        .map(Option::unwrap)
        .collect()
}

pub fn scan_refs(text: &str) -> Vec<String> {
    let prefix = format!("{NIX_STORE}/");
    let bytes = text.as_bytes();
    let mut out: Vec<String> = memchr::memmem::find_iter(bytes, prefix.as_bytes())
        .filter_map(|i| {
            let rest = &bytes[i + prefix.len()..];
            let hash_ok = rest.len() > 33
                && rest[..32].iter().all(|c| NIXBASE32.contains(c))
                && rest[32] == b'-';
            hash_ok.then(|| {
                let end = rest[33..]
                    .iter()
                    .position(|c| !(c.is_ascii_alphanumeric() || b"+._?=-".contains(c)))
                    .map_or(rest.len(), |p| p + 33);
                String::from_utf8_lossy(&rest[..end]).into_owned()
            })
        })
        .collect();
    out.sort();
    out.dedup();
    out
}

const NIXBASE32: &[u8] = b"0123456789abcdfghijklmnpqrsvwxyz";
