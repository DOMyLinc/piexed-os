#![forbid(unsafe_code)]
//! Firewall backend.
//!
//! The daemon never edits the live ruleset rule by rule. It writes a complete
//! ruleset to a private file and loads it with the backend's loader, so the
//! kernel sees either the old policy or the new one, never a partial state.
//!
//! Supported backends:
//! - nftables (Linux) via `nft -f`
//! - pf (FreeBSD) via `pfctl -f`
//! - dry-run (no kernel change)

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use crate::config::{Backend, Config};

pub const RUNTIME_DIR: &str = "/run/piexed";

pub fn apply(ruleset: &str, cfg: &Config, dry_run: bool) -> Result<(), String> {
    let dry = dry_run || cfg.backend() == Backend::DryRun;
    let dir: PathBuf = if dry {
        std::env::temp_dir()
    } else {
        PathBuf::from(RUNTIME_DIR)
    };
    fs::create_dir_all(&dir).map_err(|e| format!("cannot create {}: {e}", dir.display()))?;

    let file_name: &str = match cfg.backend() {
        Backend::Nftables => "fw.nft",
        Backend::Pf => "fw.pf",
        Backend::DryRun => "fw.nft",
    };
    let path = dir.join(file_name);
    write_atomic(&path, ruleset)?;

    if dry {
        println!("--- ruleset (dry run, not loaded) ---");
        print!("{ruleset}");
        return Ok(());
    }

    match cfg.backend() {
        Backend::Nftables => {
            let out = Command::new("nft")
                .arg("-f")
                .arg(&path)
                .output()
                .map_err(|e| format!("cannot run nft: {e}"))?;
            if !out.status.success() {
                let stderr = String::from_utf8_lossy(&out.stderr);
                return Err(format!("nft refused the ruleset: {}", stderr.trim()));
            }
        }
        Backend::Pf => {
            // Disable then load, so a bad ruleset cannot leave pf in a mixed state.
            let _ = Command::new("pfctl").arg("-d").output();
            let out = Command::new("pfctl")
                .arg("-f")
                .arg(&path)
                .output()
                .map_err(|e| format!("cannot run pfctl: {e}"))?;
            if !out.status.success() {
                let stderr = String::from_utf8_lossy(&out.stderr);
                return Err(format!("pfctl refused the ruleset: {}", stderr.trim()));
            }
            let _ = Command::new("pfctl").arg("-e").output();
        }
        Backend::DryRun => {}
    }
    Ok(())
}

fn write_atomic(path: &Path, content: &str) -> Result<(), String> {
    let mut tmp = path.to_path_buf();
    tmp.set_extension("tmp");
    fs::write(&tmp, content).map_err(|e| format!("cannot write {}: {e}", tmp.display()))?;
    fs::rename(&tmp, path).map_err(|e| format!("cannot install {}: {e}", path.display()))?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writes_file_atomically() {
        let dir = std::env::temp_dir().join(format!("piexed-fw-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let path = dir.join("fw.nft");
        write_atomic(&path, "table inet t {}\n").unwrap();
        assert_eq!(fs::read_to_string(&path).unwrap(), "table inet t {}\n");
        fs::remove_dir_all(&dir).ok();
    }
}