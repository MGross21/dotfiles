use std::fs;
use std::io::{self, Read};
use std::os::unix::fs::{PermissionsExt, symlink};
use std::path::{Path, PathBuf};

use anyhow::{Result, bail, ensure};
use memchr::memmem;
use sha2::{Digest, Sha256};

use crate::NIX_STORE;

pub struct HashingReader<R> {
    inner: R,
    hasher: Sha256,
    pub count: u64,
}

impl<R: Read> HashingReader<R> {
    pub fn new(inner: R) -> Self {
        Self {
            inner,
            hasher: Sha256::new(),
            count: 0,
        }
    }

    pub fn finish(self) -> [u8; 32] {
        self.hasher.finalize().into()
    }
}

impl<R: Read> Read for HashingReader<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        let n = self.inner.read(buf)?;
        self.hasher.update(&buf[..n]);
        self.count += n as u64;
        Ok(n)
    }
}

#[derive(Default)]
pub struct Stats {
    pub files: u64,
    pub patched: u64,
    pub bytes: u64,
    pub macho_patched: Vec<PathBuf>,
}

pub struct Unpacker<'a, R> {
    r: R,
    dest: &'a [u8],
    pub stats: Stats,
}

const TOKEN_MAX: u64 = 4096;

impl<'a, R: Read> Unpacker<'a, R> {
    pub fn new(r: R, dest: &'a str) -> Self {
        Self {
            r,
            dest: dest.as_bytes(),
            stats: Stats::default(),
        }
    }

    pub fn into_inner(self) -> (R, Stats) {
        (self.r, self.stats)
    }

    fn u64(&mut self) -> Result<u64> {
        let mut b = [0u8; 8];
        self.r.read_exact(&mut b)?;
        Ok(u64::from_le_bytes(b))
    }

    fn bytes(&mut self, max: u64) -> Result<Vec<u8>> {
        let len = self.u64()?;
        ensure!(len <= max, "nar: field too long ({len})");
        let mut buf = vec![0u8; usize::try_from(len)?];
        self.r.read_exact(&mut buf)?;
        let pad = (8 - len % 8) % 8;
        let mut p = [0u8; 8];
        self.r.read_exact(&mut p[..pad as usize])?;
        ensure!(p.iter().all(|&b| b == 0), "nar: nonzero padding");
        Ok(buf)
    }

    fn token(&mut self) -> Result<Vec<u8>> {
        self.bytes(TOKEN_MAX)
    }

    fn expect(&mut self, want: &[u8]) -> Result<()> {
        let got = self.token()?;
        ensure!(
            got == want,
            "nar: expected {:?}, got {:?}",
            String::from_utf8_lossy(want),
            String::from_utf8_lossy(&got)
        );
        Ok(())
    }

    fn rewrite(&self, data: &mut [u8]) -> bool {
        let hits: Vec<usize> = memmem::find_iter(data, NIX_STORE.as_bytes()).collect();
        for &i in &hits {
            data[i..i + self.dest.len()].copy_from_slice(self.dest);
        }
        !hits.is_empty()
    }

    pub fn unpack(&mut self, path: &Path) -> Result<()> {
        self.expect(b"nix-archive-1")?;
        self.node(path)
    }

    fn node(&mut self, path: &Path) -> Result<()> {
        self.expect(b"(")?;
        self.expect(b"type")?;
        match self.token()?.as_slice() {
            b"regular" => {
                let mut tok = self.token()?;
                let mut executable = false;
                if tok == b"executable" {
                    self.expect(b"")?;
                    executable = true;
                    tok = self.token()?;
                }
                ensure!(tok == b"contents", "nar: expected contents");
                let mut data = self.bytes(u64::MAX)?;
                let patched = self.rewrite(&mut data);
                fs::write(path, &data)?;
                fs::set_permissions(
                    path,
                    fs::Permissions::from_mode(if executable { 0o755 } else { 0o644 }),
                )?;
                self.stats.files += 1;
                self.stats.bytes += data.len() as u64;
                if patched {
                    self.stats.patched += 1;
                    if is_macho(&data) {
                        self.stats.macho_patched.push(path.to_owned());
                    }
                }
                self.expect(b")")?;
            }
            b"symlink" => {
                self.expect(b"target")?;
                let mut target = self.token()?;
                self.rewrite(&mut target);
                symlink(String::from_utf8(target)?, path)?;
                self.expect(b")")?;
            }
            b"directory" => {
                fs::create_dir(path)?;
                loop {
                    match self.token()?.as_slice() {
                        b")" => break,
                        b"entry" => {
                            self.expect(b"(")?;
                            self.expect(b"name")?;
                            let name = String::from_utf8(self.token()?)?;
                            ensure!(
                                !name.is_empty()
                                    && name != "."
                                    && name != ".."
                                    && !name.contains('/'),
                                "nar: bad entry name {name:?}"
                            );
                            self.expect(b"node")?;
                            self.node(&path.join(name))?;
                            self.expect(b")")?;
                        }
                        other => bail!("nar: unexpected {:?}", String::from_utf8_lossy(other)),
                    }
                }
            }
            other => bail!("nar: unknown type {:?}", String::from_utf8_lossy(other)),
        }
        Ok(())
    }
}

fn is_macho(data: &[u8]) -> bool {
    match data.get(..8) {
        Some([0xcf | 0xce, 0xfa, 0xed, 0xfe, ..]) => true,
        Some([0xca, 0xfe, 0xba, 0xbe | 0xbf, a, b, c, d]) => {
            u32::from_be_bytes([*a, *b, *c, *d]) < 20
        }
        _ => false,
    }
}

pub fn make_readonly(path: &Path) -> io::Result<()> {
    let meta = fs::symlink_metadata(path)?;
    if meta.is_dir() {
        for e in fs::read_dir(path)? {
            make_readonly(&e?.path())?;
        }
        fs::set_permissions(path, fs::Permissions::from_mode(0o555))
    } else if meta.is_file() {
        let mode = if meta.permissions().mode() & 0o111 != 0 {
            0o555
        } else {
            0o444
        };
        fs::set_permissions(path, fs::Permissions::from_mode(mode))
    } else {
        Ok(())
    }
}

pub fn remove_tree(path: &Path) -> io::Result<()> {
    let meta = fs::symlink_metadata(path)?;
    if meta.is_dir() {
        fs::set_permissions(path, fs::Permissions::from_mode(0o755))?;
        for e in fs::read_dir(path)? {
            remove_tree(&e?.path())?;
        }
        fs::remove_dir(path)
    } else {
        fs::remove_file(path)
    }
}
