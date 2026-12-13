use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::{Path, PathBuf};
use std::process::Command;

use anyhow::{Context, Result, bail, ensure};
use serde::Deserialize;

use crate::profile::Profiles;
use crate::store::{Fetcher, Store, scan_refs};

#[derive(Deserialize)]
pub struct Manifest {
    packages: Vec<String>,
    #[serde(default)]
    generated: Vec<Generated>,
    #[serde(default)]
    files: BTreeMap<String, FileEntry>,
    #[serde(default, rename = "launchAgents")]
    launch_agents: BTreeMap<String, String>,
    #[serde(default)]
    defaults: Defaults,
    #[serde(default)]
    brewfile: String,
    #[serde(default)]
    fonts: Vec<String>,
    #[serde(default)]
    unresolved: Vec<String>,
}

#[derive(Deserialize)]
struct Generated {
    path: String,
    destination: String,
    text: String,
    #[serde(default)]
    executable: bool,
}

#[derive(Deserialize)]
#[serde(tag = "type", rename_all = "lowercase")]
enum FileEntry {
    Text {
        text: String,
        #[serde(default)]
        executable: bool,
    },
    Symlink {
        target: String,
    },
}

#[derive(Deserialize, Default)]
struct Defaults {
    #[serde(default)]
    user: String,
    #[serde(default)]
    system: String,
}

pub struct Options {
    pub home: PathBuf,
    pub brew: bool,
    pub macos: bool,
}

impl Manifest {
    pub fn load(path: &Path) -> Result<Self> {
        let raw = if path == Path::new("-") {
            std::io::read_to_string(std::io::stdin())?
        } else {
            fs::read_to_string(path).with_context(|| format!("reading {}", path.display()))?
        };
        Ok(serde_json::from_str(&raw)?)
    }

    fn texts(&self) -> impl Iterator<Item = &str> {
        let files = self.files.values().map(|f| match f {
            FileEntry::Text { text, .. } => text.as_str(),
            FileEntry::Symlink { target } => target.as_str(),
        });
        files
            .chain(self.launch_agents.values().map(String::as_str))
            .chain(self.generated.iter().map(|g| g.text.as_str()))
            .chain([self.defaults.user.as_str(), self.defaults.system.as_str()])
    }
}

pub fn apply(
    store: &Store,
    fetcher: &Fetcher,
    profiles: &Profiles,
    state: &Path,
    m: &Manifest,
    opts: &Options,
) -> Result<()> {
    for u in &m.unresolved {
        eprintln!("unresolved file (not managed): {u}");
    }

    let mut generated = Vec::new();
    let mut made = 0;
    for g in &m.generated {
        let base = store.base(&g.path)?;
        made += usize::from(store.put_generated(&base, &g.destination, &g.text, g.executable)?);
        generated.push(base);
    }
    eprintln!(
        "generated {made} new store paths locally ({} total)",
        generated.len()
    );

    let packages: Vec<String> = m
        .packages
        .iter()
        .map(|p| store.base(p))
        .collect::<Result<_>>()?;
    let referenced: BTreeSet<String> = m
        .texts()
        .flat_map(scan_refs)
        .filter(|r| !generated.contains(r))
        .collect();
    let gen_refs: Vec<String> = generated
        .iter()
        .map(|g| store.refs(g))
        .collect::<Result<Vec<_>>>()?
        .concat();
    let mut want = packages.clone();
    want.extend(referenced.iter().cloned());
    want.extend(gen_refs);
    let fonts: Vec<String> = m
        .fonts
        .iter()
        .map(|p| store.base(p))
        .collect::<Result<_>>()?;
    want.extend(fonts.iter().cloned());
    let present: BTreeSet<String> = fetcher.fetch(&want, true)?.into_iter().collect();
    for r in referenced.iter().filter(|r| !present.contains(*r)) {
        eprintln!("warning: config references uncached path {r}");
    }

    let roots: Vec<String> = packages
        .into_iter()
        .filter(|p| present.contains(p))
        .collect();
    let live: Vec<String> = present.iter().chain(&generated).cloned().collect();
    let (n, conflicts) = profiles.switch_with(store, &roots, &live)?;
    eprintln!(
        "generation {n}: {} packages, {conflicts} conflicting files (first wins)",
        roots.len()
    );

    let (written, backed_up, removed) = apply_files(store, state, &opts.home, &m.files)?;
    eprintln!("home: {written} files written, {backed_up} backed up, {removed} removed");

    if opts.macos {
        let sources: Vec<PathBuf> = std::iter::once(profiles.current_dir())
            .chain(
                fonts
                    .iter()
                    .filter(|f| present.contains(*f))
                    .map(|f| store.path(f)),
            )
            .map(|p| p.join("share/fonts"))
            .collect();
        eprintln!("fonts: {} installed", copy_fonts(&sources, &opts.home)?);
        apply_agents(store, state, &opts.home, &m.launch_agents)?;
        if !m.defaults.user.trim().is_empty() {
            run(
                "defaults",
                Command::new("/bin/bash")
                    .arg("-c")
                    .arg(store.rewrite(&m.defaults.user)),
            );
        }
        if !m.defaults.system.trim().is_empty() {
            let path = state.join("system-defaults.sh");
            fs::write(&path, store.rewrite(&m.defaults.system))?;
            eprintln!("system defaults need root: sudo bash {}", path.display());
        }
    }

    if !m.brewfile.trim().is_empty() {
        let path = state.join("Brewfile");
        fs::write(&path, &m.brewfile)?;
        if opts.brew {
            run(
                "brew bundle",
                Command::new("brew")
                    .args(["bundle", "--no-upgrade", "--file"])
                    .arg(&path),
            );
        } else {
            eprintln!("brew: skipped; run brew bundle --file {}", path.display());
        }
    }
    Ok(())
}

fn run(what: &str, cmd: &mut Command) {
    match cmd.status() {
        Ok(s) if s.success() => eprintln!("{what}: ok"),
        Ok(s) => eprintln!("warning: {what} exited with {s}"),
        Err(e) => eprintln!("warning: {what} failed to start: {e}"),
    }
}

fn read_list(path: &Path) -> BTreeSet<String> {
    fs::read_to_string(path)
        .map(|s| s.lines().map(str::to_owned).collect())
        .unwrap_or_default()
}

fn apply_files(
    store: &Store,
    state: &Path,
    home: &Path,
    files: &BTreeMap<String, FileEntry>,
) -> Result<(usize, usize, usize)> {
    let list = state.join("home-files");
    let old = read_list(&list);
    let (mut written, mut backed_up, mut removed) = (0, 0, 0);

    for (rel, entry) in files {
        ensure!(
            !rel.starts_with('/') && !rel.split('/').any(|c| c == ".."),
            "unsafe target {rel:?}"
        );
        let dst = home.join(rel);
        fs::create_dir_all(dst.parent().context("target parent")?)?;
        if let Ok(meta) = fs::symlink_metadata(&dst) {
            if !old.contains(rel) {
                let bak = PathBuf::from(format!("{}.optstore-backup", dst.display()));
                ensure!(
                    fs::symlink_metadata(&bak).is_err(),
                    "{} exists; move it away",
                    bak.display()
                );
                fs::rename(&dst, &bak)?;
                backed_up += 1;
            } else if meta.is_dir() {
                bail!("{} is a directory; refusing to replace it", dst.display());
            }
        }
        let tmp = dst.with_file_name(format!(
            ".{}.optstore-tmp",
            dst.file_name().unwrap_or_default().to_string_lossy()
        ));
        let _ = fs::remove_file(&tmp);
        match entry {
            FileEntry::Text { text, executable } => {
                fs::write(&tmp, store.rewrite(text))?;
                let mode = if *executable { 0o755 } else { 0o644 };
                fs::set_permissions(&tmp, fs::Permissions::from_mode(mode))?;
            }
            FileEntry::Symlink { target } => symlink(store.rewrite(target), &tmp)?,
        }
        fs::rename(&tmp, &dst)?;
        written += 1;
    }

    for rel in old.iter().filter(|r| !files.contains_key(*r)) {
        let p = home.join(rel);
        if fs::symlink_metadata(&p).is_ok_and(|m| !m.is_dir()) {
            fs::remove_file(&p)?;
            removed += 1;
        }
    }
    fs::write(&list, files.keys().cloned().collect::<Vec<_>>().join("\n"))?;
    Ok((written, backed_up, removed))
}

fn copy_fonts(sources: &[PathBuf], home: &Path) -> Result<usize> {
    let dst = home.join("Library/Fonts/optstore");
    if dst.exists() {
        fs::remove_dir_all(&dst)?;
    }
    fs::create_dir_all(&dst)?;
    let mut count = 0;
    let mut stack: Vec<PathBuf> = sources.iter().filter(|s| s.exists()).cloned().collect();
    while let Some(dir) = stack.pop() {
        for e in fs::read_dir(&dir)? {
            let p = e?.path();
            if fs::metadata(&p)?.is_dir() {
                stack.push(p);
            } else if p.extension().is_some_and(|x| {
                ["ttf", "otf", "ttc"].contains(&x.to_string_lossy().to_lowercase().as_str())
            }) {
                let out = dst.join(p.file_name().unwrap_or_default());
                fs::copy(&p, &out)?;
                fs::set_permissions(&out, fs::Permissions::from_mode(0o644))?;
                count += 1;
            }
        }
    }
    Ok(count)
}

fn apply_agents(
    store: &Store,
    state: &Path,
    home: &Path,
    agents: &BTreeMap<String, String>,
) -> Result<()> {
    let dir = home.join("Library/LaunchAgents");
    fs::create_dir_all(&dir)?;
    let uid = String::from_utf8(Command::new("/usr/bin/id").arg("-u").output()?.stdout)?;
    let domain = format!("gui/{}", uid.trim());
    let list = state.join("launch-agents");
    let old = read_list(&list);

    for name in old.iter().filter(|n| !agents.contains_key(*n)) {
        let label = name.trim_end_matches(".plist");
        let _ = Command::new("/bin/launchctl")
            .args(["bootout", &format!("{domain}/{label}")])
            .status();
        let _ = fs::remove_file(dir.join(name));
        eprintln!("agent {label}: removed");
    }
    for (name, text) in agents {
        let path = dir.join(name);
        let body = store.rewrite(text);
        if fs::read_to_string(&path).is_ok_and(|cur| cur == body) {
            continue;
        }
        fs::write(&path, &body)?;
        let label = name.trim_end_matches(".plist");
        let _ = Command::new("/bin/launchctl")
            .args(["bootout", &format!("{domain}/{label}")])
            .output();
        run(
            &format!("agent {label}"),
            Command::new("/bin/launchctl")
                .args(["bootstrap", &domain])
                .arg(&path),
        );
    }
    fs::write(&list, agents.keys().cloned().collect::<Vec<_>>().join("\n"))?;
    Ok(())
}
