#![forbid(unsafe_code)]
//! Control socket: local administration without a network listener.
//!
//! The socket is a Unix socket with mode 0660. Only root and members of the
//! owning group can talk to the daemon. There is no TCP control port, so the
//! attack surface does not grow with the network.

use std::io::{BufRead, BufReader, Write};
use std::net::Ipv4Addr;
use std::os::unix::fs::PermissionsExt;
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::PathBuf;
use std::str::FromStr;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

use crate::audit;
use crate::backend;
use crate::config::{Cidr, Config, Proto};
use crate::rules::{self, TokenBucket, Verdict};

const HELP: &str = "\
commands:
  status                       show policy state and uptime
  reload                       reload the policy file and re-apply
  block <cidr>                 add an IPv4 blocklist entry
  unblock <cidr>               remove an IPv4 blocklist entry
  panic                        drop all inbound traffic now
  unpanic                      leave panic mode and re-apply policy
  check <zone> <proto> <port> <ipv4>   simulate one packet
  help                         this text
  quit                         close the session";

pub struct State {
    pub cfg: Config,
    pub config_path: PathBuf,
    pub dry_run: bool,
    pub panic: bool,
    pub started: Instant,
    pub buckets: Vec<TokenBucket>,
}

impl State {
    pub fn new(cfg: Config, config_path: PathBuf, dry_run: bool) -> State {
        let mut state = State {
            cfg,
            config_path,
            dry_run,
            panic: false,
            started: Instant::now(),
            buckets: Vec::new(),
        };
        state.rebuild_buckets();
        state
    }

    fn rebuild_buckets(&mut self) {
        self.buckets = self
            .cfg
            .allow()
            .iter()
            .map(|a| TokenBucket::new(a.rate))
            .collect();
    }

    pub fn apply(&self) -> Result<(), String> {
        let ruleset = rules::compile(&self.cfg, self.panic);
        backend::apply(&ruleset, &self.cfg, self.dry_run)
    }

    pub fn audit(&self, event: &str, fields: &[(&str, &str)]) {
        if let Err(e) = audit::emit(self.cfg.log_path(), event, fields) {
            eprintln!("piexed-fw: cannot write audit log: {e}");
        }
    }
}

pub fn serve(state: Arc<Mutex<State>>) -> Result<(), String> {
    let socket_path = {
        let guard = state.lock().map_err(|_| "state lock poisoned")?;
        guard.cfg.socket_path()
    };

    if let Some(parent) = socket_path.parent() {
        std::fs::create_dir_all(parent)
            .map_err(|e| format!("cannot create {}: {e}", parent.display()))?;
    }
    // Remove a stale socket only. If a live daemon answers on the path, refuse
    // to start instead of hijacking or breaking the running instance.
    if socket_path.exists() {
        if std::os::unix::net::UnixStream::connect(&socket_path).is_ok() {
            return Err(format!(
                "another piexed-fw is already listening on {}",
                socket_path.display()
            ));
        }
        std::fs::remove_file(&socket_path)
            .map_err(|e| format!("cannot remove stale socket: {e}"))?;
    }

    let listener = UnixListener::bind(&socket_path)
        .map_err(|e| format!("cannot bind {}: {e}", socket_path.display()))?;
    std::fs::set_permissions(&socket_path, std::fs::Permissions::from_mode(0o660))
        .map_err(|e| format!("cannot set socket permissions: {e}"))?;
    listener
        .set_nonblocking(true)
        .map_err(|e| format!("cannot set non-blocking: {e}"))?;

    {
        let guard = state.lock().map_err(|_| "state lock poisoned")?;
        guard.audit("listen", &[("socket", &socket_path.to_string_lossy())]);
    }
    println!("piexed-fw: control socket {}", socket_path.display());

    loop {
        match listener.accept() {
            Ok((stream, _addr)) => {
                let shared = Arc::clone(&state);
                thread::spawn(move || {
                    if let Err(e) = handle(stream, shared) {
                        eprintln!("piexed-fw: control session error: {e}");
                    }
                });
            }
            Err(ref e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(150));
            }
            Err(e) => return Err(format!("accept failed: {e}")),
        }
    }
}

fn handle(stream: UnixStream, state: Arc<Mutex<State>>) -> std::io::Result<()> {
    stream.set_read_timeout(Some(Duration::from_secs(60)))?;
    let mut writer = stream.try_clone()?;
    writeln!(writer, "piexed-fw {} ready", env!("CARGO_PKG_VERSION"))?;
    writer.flush()?;

    for line in BufReader::new(stream).lines() {
        let line = line?;
        let line = line.trim();
        if line.is_empty() {
            continue;
        }
        if line == "quit" || line == "exit" {
            writeln!(writer, "bye")?;
            break;
        }
        let response = {
            let mut guard = match state.lock() {
                Ok(guard) => guard,
                Err(_) => {
                    writeln!(writer, "error: state lock poisoned")?;
                    break;
                }
            };
            execute(&mut guard, line)
        };
        writeln!(writer, "{response}")?;
        writer.flush()?;
    }
    Ok(())
}

fn execute(state: &mut State, line: &str) -> String {
    let parts: Vec<&str> = line.split_whitespace().collect();
    let cmd = parts[0];
    let outcome = match cmd {
        "help" => Ok(HELP.to_string()),
        "status" => Ok(status(state)),
        "reload" => reload(state),
        "block" => change_block(state, &parts, true),
        "unblock" => change_block(state, &parts, false),
        "panic" => {
            state.panic = true;
            state
                .apply()
                .map(|_| "panic mode on: all inbound traffic dropped".to_string())
        }
        "unpanic" => {
            state.panic = false;
            state
                .apply()
                .map(|_| "panic mode off: policy re-applied".to_string())
        }
        "check" => check(state, &parts),
        other => Err(format!("unknown command '{other}'; try 'help'")),
    };

    match outcome {
        Ok(message) => {
            if cmd != "check" && cmd != "status" && cmd != "help" {
                state.audit(cmd, &[("result", &message)]);
            }
            message
        }
        Err(err) => {
            state.audit("error", &[("command", cmd), ("error", &err)]);
            format!("error: {err}")
        }
    }
}

fn status(state: &State) -> String {
    let zone_list: Vec<String> = state
        .cfg
        .zones()
        .values()
        .map(|z| {
            format!(
                "{}({},trust {},{} )",
                z.name,
                z.interface,
                z.trust,
                z.policy.as_str()
            )
        })
        .collect();
    format!(
        "state: {}\nbackend: {}\nzones: {}\nserviced rules: {}\nblocklist: {} entries\nuptime: {}s\npolicy: {}",
        if state.panic { "PANIC" } else { "running" },
        if state.dry_run { "dry-run" } else { "nftables" },
        zone_list.join(", "),
        state.cfg.allow().len(),
        state.cfg.block().len(),
        state.started.elapsed().as_secs(),
        state.config_path.display(),
    )
}

fn reload(state: &mut State) -> Result<String, String> {
    let cfg = Config::load(&state.config_path)?;
    state.cfg = cfg;
    state.rebuild_buckets();
    state.apply()?;
    Ok("policy reloaded and applied".to_string())
}

fn change_block(state: &mut State, parts: &[&str], add: bool) -> Result<String, String> {
    let spec = parts
        .get(1)
        .ok_or_else(|| format!("{} needs an IPv4 CIDR", parts[0]))?;
    let cidr = Cidr::parse(spec).ok_or_else(|| format!("invalid CIDR '{spec}'"))?;
    if add {
        state.cfg.add_block(cidr);
        state.apply()?;
        Ok(format!("blocked {spec}"))
    } else {
        let removed = state.cfg.remove_block(&cidr);
        state.apply()?;
        if removed {
            Ok(format!("unblocked {spec}"))
        } else {
            Ok(format!("{spec} was not in the blocklist"))
        }
    }
}

fn check(state: &mut State, parts: &[&str]) -> Result<String, String> {
    if parts.len() != 5 {
        return Err("usage: check <zone> <tcp|udp|icmp> <port> <ipv4>".to_string());
    }
    let proto = Proto::parse(parts[2]).ok_or("proto must be tcp, udp or icmp")?;
    let port: u16 = parts[3].parse().map_err(|_| "port must be 1-65535")?;
    let src = Ipv4Addr::from_str(parts[4]).map_err(|_| "source must be an IPv4 address")?;

    let verdict = rules::evaluate(&state.cfg, parts[1], proto, port, src);
    let mut limited = false;
    for (idx, rule) in state.cfg.allow().iter().enumerate() {
        let matches = rule.zone == parts[1]
            && rule.proto == proto
            && (proto == Proto::Icmp || rule.port == port);
        if matches {
            if let Some(bucket) = state.buckets.get_mut(idx) {
                if rule.rate.is_some() && !bucket.allow(Instant::now()) {
                    limited = true;
                }
            }
        }
    }
    if limited && verdict == Verdict::Accept {
        return Ok("drop (rate limited)".to_string());
    }
    Ok(verdict.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::Config;

    const POLICY: &str = "\
zone wan iface wan0 trust 10 policy drop
allow wan 443/tcp
backend dry-run
";

    fn state() -> State {
        let cfg = Config::parse(POLICY).unwrap();
        State::new(cfg, PathBuf::from("/nonexistent"), true)
    }

    #[test]
    fn check_uses_policy_engine() {
        let mut st = state();
        assert_eq!(
            check(&mut st, &["check", "wan", "tcp", "443", "203.0.113.5"]).unwrap(),
            "accept"
        );
        assert_eq!(
            check(&mut st, &["check", "wan", "tcp", "22", "203.0.113.5"]).unwrap(),
            "drop"
        );
    }

    #[test]
    fn panic_toggles() {
        let mut st = state();
        assert_eq!(
            execute(&mut st, "panic"),
            "panic mode on: all inbound traffic dropped"
        );
        assert!(st.panic);
        assert!(execute(&mut st, "unpanic").starts_with("panic mode off"));
        assert!(!st.panic);
    }

    #[test]
    fn blocklist_changes_are_validated() {
        let mut st = state();
        assert!(execute(&mut st, "block 10.0.0.0/8").starts_with("blocked"));
        assert_eq!(st.cfg.block().len(), 1);
        assert!(execute(&mut st, "block 10.0.0.0/44").starts_with("error:"));
        assert!(execute(&mut st, "unblock 10.0.0.0/8").starts_with("unblocked"));
        assert_eq!(st.cfg.block().len(), 0);
    }

    #[test]
    fn unknown_command_errors() {
        let mut st = state();
        assert!(execute(&mut st, "explode").starts_with("error: unknown command"));
    }
}
