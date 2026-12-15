#![forbid(unsafe_code)]
//! piexed-fw — the Piexed OS enterprise firewall daemon.
//!
//! Default-deny inbound, interface zones, per-service rate limits, an IPv4
//! reputation blocklist, atomic nftables application, an append-only audit log,
//! and a local control socket.
//!
//! Design rules:
//! - no third-party crates, no allocator-heavy async runtime, no network listener;
//! - policy is compiled to nftables in one transaction;
//! - every decision path is unit-tested and reachable through `check`.

mod audit;
mod backend;
mod config;
mod control;
mod rules;

use std::path::PathBuf;
use std::process::ExitCode;
use std::sync::{Arc, Mutex};

const DEFAULT_CONFIG: &str = "/etc/piexed/fw.conf";
const VERSION: &str = env!("CARGO_PKG_VERSION");

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(err) => {
            eprintln!("piexed-fw: error: {err}");
            ExitCode::FAILURE
        }
    }
}

fn run() -> Result<(), String> {
    let mut config_path = PathBuf::from(DEFAULT_CONFIG);
    let mut dry_run = false;
    let mut check_only = false;
    let mut args = std::env::args().skip(1);

    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--config" | "-c" => {
                let path = args.next().ok_or("--config needs a path")?;
                config_path = PathBuf::from(path);
            }
            "--dry-run" | "-n" => dry_run = true,
            "--check" => check_only = true,
            "--version" | "-V" => {
                println!("piexed-fw {VERSION}");
                return Ok(());
            }
            "--help" | "-h" => {
                print_help();
                return Ok(());
            }
            other => return Err(format!("unknown argument '{other}' (try --help)")),
        }
    }

    let cfg = config::Config::load(&config_path)?;

    if check_only {
        // Print the compiled policy. Useful in CI and in package post-install
        // scripts, and it needs no privileges.
        let out = if cfg.backend() == config::Backend::Pf {
            rules::compile_pf(&cfg, false)
        } else {
            rules::compile(&cfg, false)
        };
        print!("{out}");
        return Ok(());
    }

    let state = control::State::new(cfg, config_path.clone(), dry_run);
    state.apply()?;

    if dry_run {
        // A dry run is a check, not a service. It must work as an unprivileged
        // user, so it does not touch /run, /var/log or the kernel.
        eprintln!("piexed-fw: dry-run complete, the kernel ruleset was not changed");
        return Ok(());
    }

    state.audit(
        "start",
        &[
            ("version", VERSION),
            ("policy", &config_path.to_string_lossy()),
            ("backend", "pf-or-nft"),
        ],
    );

    control::serve(Arc::new(Mutex::new(state)))
}

fn print_help() {
    println!(
        "piexed-fw {VERSION} — Piexed OS enterprise firewall

USAGE:
    piexed-fw [OPTIONS]

OPTIONS:
    -c, --config <PATH>   policy file (default {DEFAULT_CONFIG})
    -n, --dry-run         compile and write the ruleset, do not load it
        --check           print the compiled nftables ruleset and exit
    -V, --version         print version
    -h, --help            this text

CONTROL:
    connect to the Unix socket in the policy and type 'help'.
    Example: printf 'status\\n' | socat - UNIX-CONNECT:/run/piexed/fw.sock

EXIT STATUS:
    0 success, 1 configuration or nftables error"
    );
}
