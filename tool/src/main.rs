mod apply;
mod nar;
mod narinfo;
mod nixbase32;
mod profile;
mod store;

use std::env;
use std::io::{self, BufRead};
use std::path::PathBuf;

use anyhow::{Context, Result, bail};

use narinfo::TrustedKey;
use profile::Profiles;
use store::{Fetcher, Store};

pub const NIX_STORE: &str = "/nix/store";

const USAGE: &str = "usage:
  optstore fetch [--keep-going] PATH...|-   fetch closures into the store
  optstore switch [--keep-going] PATH...|-  fetch, then make a new profile generation of PATHs
  optstore rollback                         point the profile at the previous generation
  optstore apply [--no-brew] MANIFEST|-     switch to a manifest: packages, home files, agents, defaults, fonts, brew
  optstore gc [--keep N]                    drop old generations (default keep 3), delete unreachable paths

env: OPTSTORE_STORE (/opt/store), OPTSTORE_STATE (~/.local/state/optstore),
     OPTSTORE_CACHES, OPTSTORE_KEYS (space-separated), OPTSTORE_JOBS (16)";

const DEFAULT_CACHE: &str = "https://cache.nixos.org";
const DEFAULT_KEY: &str = "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=";

fn var(name: &str, default: &str) -> String {
    env::var(name).unwrap_or_else(|_| default.to_owned())
}

fn main() -> Result<()> {
    let mut args: Vec<String> = env::args().skip(1).collect();
    if args.is_empty() || args[0] == "-h" || args[0] == "--help" {
        println!("{USAGE}");
        return Ok(());
    }
    let cmd = args.remove(0);
    let keep_going = take_flag(&mut args, "--keep-going");
    let no_brew = take_flag(&mut args, "--no-brew");

    let store = Store::open(&var("OPTSTORE_STORE", "/opt/store"))?;
    let state = env::var_os("OPTSTORE_STATE").map_or_else(
        || PathBuf::from(env::var_os("HOME").unwrap_or_default()).join(".local/state/optstore"),
        PathBuf::from,
    );

    let fetcher = || -> Result<Fetcher<'_>> {
        let keys = var("OPTSTORE_KEYS", DEFAULT_KEY)
            .split_whitespace()
            .map(TrustedKey::parse)
            .collect::<Result<_>>()?;
        let caches = var("OPTSTORE_CACHES", DEFAULT_CACHE)
            .split_whitespace()
            .map(|c| c.trim_end_matches('/').to_owned())
            .collect();
        let jobs = var("OPTSTORE_JOBS", "16")
            .parse()
            .context("OPTSTORE_JOBS")?;
        Ok(Fetcher::new(&store, caches, keys, jobs))
    };

    match cmd.as_str() {
        "fetch" => {
            fetcher()?.fetch(&paths(&store, &args)?, keep_going)?;
        }
        "switch" => {
            let roots = fetcher()?.fetch(&paths(&store, &args)?, keep_going)?;
            let (n, conflicts) = Profiles::open(&state)?.switch(&store, &roots)?;
            eprintln!(
                "generation {n}: {} roots, {conflicts} conflicting files (first wins)",
                roots.len()
            );
            println!("{}", state.join("current").display());
        }
        "apply" => {
            let manifest = apply::Manifest::load(args.first().context("apply MANIFEST")?.as_ref())?;
            let opts = apply::Options {
                home: env::var_os("OPTSTORE_HOME")
                    .or_else(|| env::var_os("HOME"))
                    .map(PathBuf::from)
                    .context("HOME unset")?,
                brew: !no_brew,
                macos: cfg!(target_os = "macos"),
            };
            let profiles = Profiles::open(&state)?;
            apply::apply(&store, &fetcher()?, &profiles, &state, &manifest, &opts)?;
        }
        "rollback" => {
            eprintln!("now at generation {}", Profiles::open(&state)?.rollback()?);
        }
        "gc" => {
            let keep = match args.iter().position(|a| a == "--keep") {
                Some(i) => args.get(i + 1).context("--keep N")?.parse()?,
                None => 3,
            };
            let live = Profiles::open(&state)?.prune(keep)?;
            let (removed, kept) = store.gc(&live)?;
            eprintln!("gc: removed {removed} paths, kept {kept}");
        }
        _ => bail!("unknown command {cmd:?}\n{USAGE}"),
    }
    Ok(())
}

fn take_flag(args: &mut Vec<String>, flag: &str) -> bool {
    let before = args.len();
    args.retain(|a| a != flag);
    args.len() != before
}

fn paths(store: &Store, args: &[String]) -> Result<Vec<String>> {
    let raw: Vec<String> = if args == ["-"] {
        io::stdin().lock().lines().collect::<io::Result<_>>()?
    } else {
        args.to_vec()
    };
    raw.iter()
        .map(|s| s.trim())
        .filter(|s| !s.is_empty())
        .map(|s| store.base(s))
        .collect()
}
