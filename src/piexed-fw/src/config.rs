#![forbid(unsafe_code)]
//! Policy parsing for the Piexed OS firewall daemon.
//!
//! The policy language is a small, line-oriented format. It is not TOML and it is
//! not a scripting language: a policy file cannot execute anything.
//!
//! ```text
//! # interfaces
//! zone wan   iface wlp2s0 trust 10 policy drop
//! zone lan   iface enp3s0 trust 90 policy drop
//! zone local iface lo     trust 100 policy accept
//!
//! # inbound services
//! allow lan 22/tcp rate 6/m
//! allow wan 443/tcp
//! allow wan 53/udp
//! ping  wan
//!
//! # reputation feed
//! block 185.220.101.0/24
//! block 10.0.0.0/8
//!
//! # daemon
//! backend nftables
//! log /var/log/piexed/fw.jsonl
//! socket /run/piexed/fw.sock
//! ```

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

pub const DEFAULT_LOG: &str = "/var/log/piexed/fw.jsonl";
pub const DEFAULT_SOCKET: &str = "/run/piexed/fw.sock";

/// Trust score at or above which a zone may forward traffic to another
/// high-trust zone. Below it, forwarding stays closed.
pub const FORWARD_TRUST: u8 = 80;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Proto {
    Tcp,
    Udp,
    Icmp,
}

impl Proto {
    pub fn parse(s: &str) -> Option<Proto> {
        match s {
            "tcp" => Some(Proto::Tcp),
            "udp" => Some(Proto::Udp),
            "icmp" => Some(Proto::Icmp),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Proto::Tcp => "tcp",
            Proto::Udp => "udp",
            Proto::Icmp => "icmp",
        }
    }

    /// nftables match keyword, or an empty string when no port is involved.
    pub fn nft(self) -> &'static str {
        match self {
            Proto::Tcp => "tcp",
            Proto::Udp => "udp",
            Proto::Icmp => "icmp",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Policy {
    Drop,
    Reject,
    Accept,
}

impl Policy {
    pub fn parse(s: &str) -> Option<Policy> {
        match s {
            "drop" => Some(Policy::Drop),
            "reject" => Some(Policy::Reject),
            "accept" => Some(Policy::Accept),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            Policy::Drop => "drop",
            Policy::Reject => "reject",
            Policy::Accept => "accept",
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Zone {
    pub name: String,
    pub interface: String,
    pub trust: u8,
    pub policy: Policy,
}

/// Refill rate for a token bucket. `per_secs` is 1, 60, or 3600.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Rate {
    pub count: u32,
    pub per_secs: u64,
}

impl Rate {
    /// Human form used in the nftables ruleset, e.g. `6/minute`.
    pub fn nft(&self) -> String {
        let unit = match self.per_secs {
            1 => "second",
            60 => "minute",
            _ => "hour",
        };
        format!("{}/{}", self.count, unit)
    }

    /// Burst is one second worth of tokens, minimum one packet.
    pub fn burst(&self) -> u32 {
        let b = self.count as u64 * 1 / self.per_secs.max(1);
        if self.per_secs >= 60 {
            self.count.max(1)
        } else {
            b.max(1) as u32
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Allow {
    pub zone: String,
    pub port: u16,
    pub proto: Proto,
    pub rate: Option<Rate>,
}

/// IPv4 CIDR block. IPv6 blocklists are handled by nftables sets in a later
/// revision; the compiler documents this limitation instead of faking support.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Cidr {
    pub net: u32,
    pub prefix: u8,
}

impl Cidr {
    pub fn parse(s: &str) -> Option<Cidr> {
        let (addr, prefix) = match s.split_once('/') {
            Some((a, p)) => (a, Some(p)),
            None => (s, None),
        };
        let octets: Vec<&str> = addr.split('.').collect();
        if octets.len() != 4 {
            return None;
        }
        let mut net: u32 = 0;
        for octet in octets {
            let value: u32 = octet.parse().ok()?;
            if value > 255 {
                return None;
            }
            net = (net << 8) | value;
        }
        let prefix: u8 = match prefix {
            Some(p) => p.parse().ok()?,
            None => 32,
        };
        if prefix > 32 {
            return None;
        }
        net &= mask(prefix);
        Some(Cidr { net, prefix })
    }

    pub fn contains(&self, addr: u32) -> bool {
        addr & mask(self.prefix) == self.net
    }
}

fn mask(prefix: u8) -> u32 {
    if prefix == 0 {
        0
    } else {
        u32::MAX << (32 - prefix)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Backend {
    Nftables,
    Pf,
    DryRun,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Config {
    log_path: PathBuf,
    socket_path: PathBuf,
    backend: Backend,
    log_drops: bool,
    stealth: bool,
    zones: BTreeMap<String, Zone>,
    allow: Vec<Allow>,
    block: Vec<Cidr>,
}

impl Default for Config {
    fn default() -> Config {
        Config {
            log_path: PathBuf::from(DEFAULT_LOG),
            socket_path: PathBuf::from(DEFAULT_SOCKET),
            backend: Backend::Nftables,
            log_drops: true,
            stealth: true,
            zones: BTreeMap::new(),
            allow: Vec::new(),
            block: Vec::new(),
        }
    }
}

impl Config {
    pub fn load(path: &Path) -> Result<Config, String> {
        let text = fs::read_to_string(path)
            .map_err(|e| format!("cannot read policy {}: {e}", path.display()))?;
        Config::parse(&text)
    }

    pub fn parse(text: &str) -> Result<Config, String> {
        let mut cfg = Config::default();
        for (idx, raw) in text.lines().enumerate() {
            let line_no = idx + 1;
            let line = match raw.find('#') {
                Some(pos) => &raw[..pos],
                None => raw,
            }
            .trim();
            if line.is_empty() {
                continue;
            }
            let tokens: Vec<&str> = line.split_whitespace().collect();
            cfg.apply_line(&tokens)
                .map_err(|e| format!("policy line {line_no}: {e}"))?;
        }
        cfg.validate()?;
        Ok(cfg)
    }

    fn apply_line(&mut self, tokens: &[&str]) -> Result<(), String> {
        match tokens[0] {
            "zone" => self.parse_zone(tokens),
            "allow" => self.parse_allow(tokens),
            "ping" => self.parse_ping(tokens),
            "block" => self.parse_block(tokens),
            "log" => {
                let path = tokens.get(1).ok_or("log needs a path")?;
                self.log_path = PathBuf::from(path);
                Ok(())
            }
            "socket" => {
                let path = tokens.get(1).ok_or("socket needs a path")?;
                self.socket_path = PathBuf::from(path);
                Ok(())
            }
            "backend" => {
                self.backend = match tokens.get(1).copied() {
                    Some("nftables") => Backend::Nftables,
                    Some("pf") => Backend::Pf,
                    Some("dry-run") => Backend::DryRun,
                    _ => return Err("backend must be 'nftables', 'pf' or 'dry-run'".into()),
                };
                Ok(())
            }
            "stealth" => {
                self.stealth = match tokens.get(1).copied() {
                    Some("on") => true,
                    Some("off") => false,
                    _ => return Err("stealth must be 'on' or 'off'".into()),
                };
                Ok(())
            }
            "log-drops" => {
                self.log_drops = match tokens.get(1).copied() {
                    Some("on") => true,
                    Some("off") => false,
                    _ => return Err("log-drops must be 'on' or 'off'".into()),
                };
                Ok(())
            }
            other => Err(format!("unknown directive '{other}'")),
        }
    }

    fn parse_zone(&mut self, tokens: &[&str]) -> Result<(), String> {
        let name = tokens.get(1).ok_or("zone needs a name")?;
        validate_ident(name, "zone name")?;
        if self.zones.contains_key(*name) {
            return Err(format!("zone '{name}' already defined"));
        }
        let mut interface: Option<&str> = None;
        let mut trust: Option<u8> = None;
        let mut policy: Option<Policy> = None;
        let mut i = 2;
        while i + 1 < tokens.len() {
            match tokens[i] {
                "iface" => {
                    validate_iface(tokens[i + 1])?;
                    interface = Some(tokens[i + 1]);
                }
                "trust" => {
                    let value: u8 = tokens[i + 1]
                        .parse()
                        .map_err(|_| "trust must be a number 0-100")?;
                    if value > 100 {
                        return Err("trust must be a number 0-100".into());
                    }
                    trust = Some(value);
                }
                "policy" => {
                    policy = Some(
                        Policy::parse(tokens[i + 1])
                            .ok_or("policy must be drop, reject or accept")?,
                    );
                }
                other => return Err(format!("unknown zone key '{other}'")),
            }
            i += 2;
        }
        if i != tokens.len() {
            return Err("zone key without a value".into());
        }
        self.zones.insert(
            (*name).to_string(),
            Zone {
                name: (*name).to_string(),
                interface: interface
                    .ok_or_else(|| format!("zone '{name}' needs an iface"))?
                    .to_string(),
                trust: trust.ok_or_else(|| format!("zone '{name}' needs a trust score"))?,
                policy: policy.ok_or_else(|| format!("zone '{name}' needs a policy"))?,
            },
        );
        Ok(())
    }

    fn parse_allow(&mut self, tokens: &[&str]) -> Result<(), String> {
        let zone = tokens.get(1).ok_or("allow needs a zone")?;
        let service = tokens.get(2).ok_or("allow needs <port>/<proto>")?;
        let (port_s, proto_s) = service
            .split_once('/')
            .ok_or("service must look like 443/tcp")?;
        let port: u16 = port_s.parse().map_err(|_| "port must be 1-65535")?;
        if port == 0 {
            return Err("port must be 1-65535".into());
        }
        let proto = Proto::parse(proto_s).ok_or("proto must be tcp, udp or icmp")?;
        let mut rate = None;
        if tokens.len() > 3 {
            if tokens[3] != "rate" {
                return Err("only the optional 'rate' key follows a service".into());
            }
            let spec = tokens.get(4).ok_or("rate needs <count>/<unit>")?;
            rate = Some(parse_rate(spec)?);
        }
        if tokens.len() > 5 {
            return Err("too many arguments for allow".into());
        }
        self.allow.push(Allow {
            zone: (*zone).to_string(),
            port,
            proto,
            rate,
        });
        Ok(())
    }

    /// `ping <zone>` allows ICMP echo-request from that zone.
    fn parse_ping(&mut self, tokens: &[&str]) -> Result<(), String> {
        let zone = tokens.get(1).ok_or("ping needs a zone")?;
        self.allow.push(Allow {
            zone: (*zone).to_string(),
            port: 8,
            proto: Proto::Icmp,
            rate: Some(Rate {
                count: 5,
                per_secs: 1,
            }),
        });
        Ok(())
    }

    fn parse_block(&mut self, tokens: &[&str]) -> Result<(), String> {
        let spec = tokens.get(1).ok_or("block needs a CIDR")?;
        let cidr = Cidr::parse(spec).ok_or_else(|| format!("invalid CIDR '{spec}'"))?;
        if !self.block.contains(&cidr) {
            self.block.push(cidr);
        }
        Ok(())
    }

    fn validate(&self) -> Result<(), String> {
        if self.zones.is_empty() {
            return Err("policy defines no zones; at least one is required".into());
        }
        for allow in &self.allow {
            if !self.zones.contains_key(&allow.zone) {
                return Err(format!("rule refers to unknown zone '{}'", allow.zone));
            }
        }
        let mut seen: Vec<(String, u16, Proto)> = Vec::new();
        for allow in &self.allow {
            let key = (allow.zone.clone(), allow.port, allow.proto);
            if seen.contains(&key) {
                return Err(format!(
                    "duplicate rule {}/{} in zone '{}'",
                    allow.port,
                    allow.proto.as_str(),
                    allow.zone
                ));
            }
            seen.push(key);
        }
        Ok(())
    }

    // Read-only accessors keep fields private so a caller cannot inject an
    // unvalidated interface name into the ruleset.

    pub fn log_path(&self) -> &Path {
        &self.log_path
    }

    pub fn socket_path(&self) -> PathBuf {
        self.socket_path.clone()
    }

    pub fn backend(&self) -> Backend {
        self.backend
    }

    pub fn log_drops(&self) -> bool {
        self.log_drops
    }

    pub fn stealth(&self) -> bool {
        self.stealth
    }

    pub fn zones(&self) -> &BTreeMap<String, Zone> {
        &self.zones
    }

    pub fn allow(&self) -> &[Allow] {
        &self.allow
    }

    pub fn block(&self) -> &[Cidr] {
        &self.block
    }

    pub fn add_block(&mut self, cidr: Cidr) {
        if !self.block.contains(&cidr) {
            self.block.push(cidr);
        }
    }

    pub fn remove_block(&mut self, cidr: &Cidr) -> bool {
        let before = self.block.len();
        self.block.retain(|c| c != cidr);
        before != self.block.len()
    }
}

fn parse_rate(spec: &str) -> Result<Rate, String> {
    let (count_s, unit) = spec.split_once('/').ok_or("rate must look like 6/m")?;
    let count: u32 = count_s.parse().map_err(|_| "rate count must be a number")?;
    if count == 0 {
        return Err("rate count must be at least 1".into());
    }
    let per_secs = match unit {
        "s" => 1,
        "m" => 60,
        "h" => 3600,
        _ => return Err("rate unit must be s, m or h".into()),
    };
    Ok(Rate { count, per_secs })
}

fn validate_ident(name: &str, what: &str) -> Result<(), String> {
    if name.is_empty() || name.len() > 32 {
        return Err(format!("{what} must be 1-32 characters"));
    }
    if !name
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
    {
        return Err(format!("{what} may only use letters, digits, '-' and '_'"));
    }
    Ok(())
}

/// Linux interface names are short and restricted. Enforcing this here prevents
/// policy from injecting nftables syntax through an interface name.
fn validate_iface(name: &str) -> Result<(), String> {
    if name.is_empty() || name.len() > 15 {
        return Err("interface name must be 1-15 characters".into());
    }
    if !name
        .chars()
        .all(|c| c.is_ascii_alphanumeric() || matches!(c, '-' | '_' | '.' | ':'))
    {
        return Err(format!("invalid interface name '{name}'"));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    const SAMPLE: &str = "\
# test policy
zone wan iface wan0 trust 10 policy drop
zone lan iface lan0 trust 90 policy drop
zone local iface lo trust 100 policy accept
allow wan 443/tcp
allow wan 53/udp
allow lan 22/tcp rate 6/m
allow wan 8/icmp
block 185.220.101.0/24
backend dry-run
";

    #[test]
    fn parses_sample_policy() {
        let cfg = Config::parse(SAMPLE).expect("policy must parse");
        assert_eq!(cfg.zones().len(), 3);
        assert_eq!(cfg.allow().len(), 4);
        assert_eq!(cfg.block().len(), 1);
        assert_eq!(cfg.backend(), Backend::DryRun);
        let ssh = cfg
            .allow()
            .iter()
            .find(|a| a.zone == "lan" && a.port == 22)
            .expect("ssh rule");
        assert_eq!(
            ssh.rate,
            Some(Rate {
                count: 6,
                per_secs: 60
            })
        );
    }

    #[test]
    fn rejects_unknown_zone() {
        let err = Config::parse("zone lan iface lan0 trust 10 policy drop\nallow wan 22/tcp")
            .expect_err("unknown zone must fail");
        assert!(err.contains("unknown zone"));
    }

    #[test]
    fn rejects_injection_in_interface() {
        let err = Config::parse("zone wan iface \"wan;flush\" trust 10 policy drop")
            .expect_err("injection must fail");
        assert!(err.contains("interface"));
    }

    #[test]
    fn rejects_duplicate_zone_and_rule() {
        assert!(Config::parse(
            "zone a iface a0 trust 10 policy drop\nzone a iface a1 trust 10 policy drop"
        )
        .is_err());
        assert!(Config::parse(
            "zone a iface a0 trust 10 policy drop\nallow a 22/tcp\nallow a 22/tcp"
        )
        .is_err());
    }

    #[test]
    fn cidr_membership() {
        let cidr = Cidr::parse("10.20.30.0/24").expect("valid cidr");
        assert!(cidr.contains(u32::from_be_bytes([10, 20, 30, 200])));
        assert!(!cidr.contains(u32::from_be_bytes([10, 20, 31, 1])));
        let host = Cidr::parse("1.2.3.4").expect("host cidr");
        assert_eq!(host.prefix, 32);
        assert!(Cidr::parse("1.2.3.4/33").is_none());
        assert!(Cidr::parse("300.1.1.1").is_none());
    }

    #[test]
    fn rate_units_map_to_nft() {
        assert_eq!(parse_rate("6/m").unwrap().nft(), "6/minute");
        assert_eq!(parse_rate("100/s").unwrap().nft(), "100/second");
        assert!(parse_rate("0/m").is_err());
        assert!(parse_rate("5/x").is_err());
    }
}
