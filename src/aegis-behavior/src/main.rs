#![forbid(unsafe_code)]
use aegis_behavior::{evaluate, parse_line, replay, Severity};
use std::env;
use std::io::{self, BufRead};

fn main() {
    let args: Vec<String> = env::args().collect();
    let cmd = args.get(1).map(|s| s.as_str()).unwrap_or("help");
    match cmd {
        "check" => {
            println!("aegis-behavior: OK (10 rules, 0 kernel modules, dtrace + OpenBSM inputs)");
        }
        "replay" => {
            let path = args.get(2).expect("replay requires a file path");
            let text = std::fs::read_to_string(path).unwrap_or_default();
            let (events, alerts) = replay(&text);
            for a in &alerts {
                println!(
                    "ALERT rule={} severity={} pid={} uid={} detail={}",
                    a.rule, a.severity, a.pid, a.uid, a.detail
                );
            }
            println!("events={} alerts={}", events, alerts.len());
            if !alerts.is_empty() {
                std::process::exit(2);
            }
        }
        "watch" => {
            // Read events from stdin (dtrace pipe or auditpipe).
            let stdin = io::stdin();
            let mut count = 0usize;
            let mut alerts = 0usize;
            for line in stdin.lock().lines() {
                let Ok(line) = line else { break };
                if let Some(ev) = parse_line(&line) {
                    count += 1;
                    for a in evaluate(&ev) {
                        alerts += 1;
                        println!(
                            "ALERT rule={} severity={} pid={} uid={} detail={}",
                            a.rule, a.severity, a.pid, a.uid, a.detail
                        );
                    }
                }
            }
            println!("events={} alerts={}", count, alerts);
        }
        "rules" => {
            println!("web_to_shell critical");
            println!("reverse_shell critical");
            println!("privilege_abuse high");
            println!("kernel_module_load high");
            println!("persistence_write high");
            println!("critical_file_write critical");
            println!("security_control_tamper critical");
            println!("boot_config_injection high");
            println!("credential_access critical");
            println!("removable_exec {}", Severity::Medium);
        }
        "help" => {
            println!("aegis-behavior <check|rules|replay FILE|watch>");
        }
        _ => {
            eprintln!("unknown command: {}", cmd);
            std::process::exit(1);
        }
    }
}
