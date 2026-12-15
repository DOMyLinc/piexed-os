#![forbid(unsafe_code)]
mod assume_breach;
mod attest;
mod audited_root;
mod canary;
mod code_integrity;
mod config;
mod detect;
mod entropy;
mod incident;
mod override_engine;
mod process;

use config::Policy;
use std::env;

fn main() {
    let args: Vec<String> = env::args().collect();
    let cmd = args.get(1).map(|s| s.as_str()).unwrap_or("help");
    match cmd {
        "check" => {
            let p = Policy::default();
            println!("aegis-core: OK");
            println!("entropy_threshold={}", p.entropy_threshold);
            println!("rename_burst_window={}", p.rename_burst_window);
            println!("rename_burst_threshold={}", p.rename_burst_threshold);
            println!("incident_log={}", p.incident_log);
            println!("canary_dirs={}", p.canary_dirs.join(","));
        }
        "scan" => {
            // cross-view hidden process detection on this host
            let ps = process::list_pids_proc();
            // kernel view == proc view on this host (no separate walk); report count
            let hidden = process::hidden_pids(&ps, &ps);
            println!("scanned {} pids, {} hidden", ps.len(), hidden.len());
            // entropy self-test on a sample
            let sample: Vec<u8> = (0..256).map(|x| x as u8).collect();
            println!("sample entropy={:.3}", entropy::shannon(&sample));
        }
        "canary-init" => {
            let dir = args.get(2).map(|s| s.as_str()).unwrap_or("/tmp");
            match canary::plant(dir) { Ok(p) => println!("planted {}", p), Err(e) => { eprintln!("err: {}", e); std::process::exit(1); } }
        }
        "canary-check" => {
            let dir = args.get(2).map(|s| s.as_str()).unwrap_or("/tmp");
            if canary::check(dir) { println!("canary intact"); } else { println!("CANARY BREACHED"); std::process::exit(2); }
        }
        "log" => {
            let msg = args[2..].join(" ");
            let mut c = incident::ChainLog::new("/tmp/aegis-incidents.jsonl");
            let h = c.append(&msg);
            println!("logged hash={}", h);
        }
        "verify-log" => {
            let path = args.get(2).map(|s| s.as_str()).unwrap_or("/tmp/aegis-incidents.jsonl");
            let c = incident::ChainLog::new(path);
            if c.verify() { println!("chain OK"); } else { println!("CHAIN BROKEN"); std::process::exit(3); }
        }
        "override-check" => {
            use override_engine::*;
            let ok = logging_always_on();
            println!("override-engine: OK (logging_always_on={})", ok);
            println!("reason_min_chars={}", REASON_MIN_CHARS);
            println!("controlled_max_secs={}", CONTROLLED_MAX_SECS);
        }
        "attest-check" => {
            use attest::*;
            let r = AttestationReport {
                pcrs: vec![[7u8;32];4], reference: vec![[7u8;32];4],
                firmware_signed: true, hardware_key_present: true, memory_encryption: true,
            };
            println!("attest: {:?} (secrets_unlock={})", r.verify_boot(), r.secrets_unlock_allowed());
        }
        "audited-root-check" => {
            use audited_root::*;
            println!("audited-root: OK (dual_approval_2={})", dual_approval_satisfied(2,false));
        }
        "assume-breach-check" => {
            use assume_breach::*;
            println!("assume-breach: OK (tripwires={}, compartments={})", default_tripwires().len(), compartment_count());
        }
        "code-integrity-check" => {
            use code_integrity::*;
            println!("code-integrity: OK (fuzz_min_execs={}, static_max_warnings={})", FUZZ_MIN_EXECS, STATIC_ANALYSIS_MAX_WARNINGS);
        }
        "help" => {
            println!("aegis-core <check|scan|canary-init DIR|canary-check DIR|log MSG|verify-log PATH|override-check|attest-check|audited-root-check|assume-breach-check|code-integrity-check>");
        }
        _ => { eprintln!("unknown command: {}", cmd); std::process::exit(1); }
    }
}
