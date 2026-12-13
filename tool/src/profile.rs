use std::fs;
use std::io;
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, bail};

use crate::store::Store;

pub struct Profiles {
    dir: PathBuf,
}

impl Profiles {
    pub fn open(dir: &Path) -> Result<Self> {
        fs::create_dir_all(dir.join("gens"))?;
        Ok(Self {
            dir: dir.to_owned(),
        })
    }

    fn generations(&self) -> Result<Vec<u32>> {
        let mut gens: Vec<u32> = fs::read_dir(self.dir.join("gens"))?
            .filter_map(|e| e.ok()?.file_name().to_str()?.parse().ok())
            .collect();
        gens.sort_unstable();
        Ok(gens)
    }

    pub fn current_dir(&self) -> PathBuf {
        self.dir.join("current")
    }

    pub fn current(&self) -> Option<u32> {
        fs::read_link(self.dir.join("current"))
            .ok()?
            .file_name()?
            .to_str()?
            .parse()
            .ok()
    }

    fn roots_file(&self, n: u32) -> PathBuf {
        self.dir.join("gens").join(format!("{n}.roots"))
    }

    fn set_current(&self, n: u32) -> Result<()> {
        let tmp = self.dir.join(".current-tmp");
        let _ = fs::remove_file(&tmp);
        symlink(format!("gens/{n}"), &tmp)?;
        fs::rename(&tmp, self.dir.join("current"))?;
        Ok(())
    }

    pub fn switch(&self, store: &Store, roots: &[String]) -> Result<(u32, u64)> {
        self.switch_with(store, roots, &[])
    }

    pub fn switch_with(
        &self,
        store: &Store,
        roots: &[String],
        also_live: &[String],
    ) -> Result<(u32, u64)> {
        let n = self.generations()?.last().map_or(1, |g| g + 1);
        let gen_dir = self.dir.join("gens").join(n.to_string());
        fs::create_dir(&gen_dir)?;
        let mut conflicts = 0;
        for r in roots {
            let src = store.path(r);
            if fs::metadata(&src)?.is_dir() {
                link_into(&src, &gen_dir, &mut conflicts)
                    .with_context(|| format!("linking {r}"))?;
            }
        }
        let live: Vec<&str> = roots.iter().chain(also_live).map(String::as_str).collect();
        fs::write(self.roots_file(n), live.join("\n"))?;
        self.set_current(n)?;
        Ok((n, conflicts))
    }

    pub fn rollback(&self) -> Result<u32> {
        let cur = self.current().context("no current generation")?;
        let Some(prev) = self.generations()?.into_iter().rfind(|&g| g < cur) else {
            bail!("no generation before {cur}");
        };
        self.set_current(prev)?;
        Ok(prev)
    }

    pub fn prune(&self, keep: usize) -> Result<Vec<String>> {
        let cur = self.current();
        let gens = self.generations()?;
        let cutoff = gens.len().saturating_sub(keep);
        let mut live = Vec::new();
        for (i, g) in gens.into_iter().enumerate() {
            if i < cutoff && Some(g) != cur {
                remove_links(&self.dir.join("gens").join(g.to_string()))?;
                fs::remove_file(self.roots_file(g))?;
            } else {
                live.extend(
                    fs::read_to_string(self.roots_file(g))?
                        .lines()
                        .map(str::to_owned),
                );
            }
        }
        Ok(live)
    }
}

fn is_dir(p: &Path) -> bool {
    fs::metadata(p).is_ok_and(|m| m.is_dir())
}

fn link_into(src: &Path, dst: &Path, conflicts: &mut u64) -> io::Result<()> {
    for e in fs::read_dir(src)? {
        let s = e?.path();
        let d = dst.join(s.file_name().unwrap());
        match fs::symlink_metadata(&d) {
            Err(_) => symlink(&s, &d)?,
            Ok(m) if m.file_type().is_symlink() && is_dir(&d) && is_dir(&s) => {
                let prev = fs::read_link(&d)?;
                fs::remove_file(&d)?;
                fs::create_dir(&d)?;
                link_into(&prev, &d, conflicts)?;
                link_into(&s, &d, conflicts)?;
            }
            Ok(m) if m.is_dir() && is_dir(&s) => link_into(&s, &d, conflicts)?,
            Ok(_) => *conflicts += 1,
        }
    }
    Ok(())
}

fn remove_links(dir: &Path) -> io::Result<()> {
    for e in fs::read_dir(dir)? {
        let p = e?.path();
        if fs::symlink_metadata(&p)?.is_dir() {
            remove_links(&p)?;
        } else {
            fs::remove_file(&p)?;
        }
    }
    fs::remove_dir(dir)
}
