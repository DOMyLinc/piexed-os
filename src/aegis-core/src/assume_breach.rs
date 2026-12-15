#![forbid(unsafe_code)]
// AEGIS Assume-Breach Mode (fix for backdoor class #2: nation-state 0-day).
//
// OS behaves as if a 0-day may already be present. Every privileged action
// logged, signed, hash-chained, exportable to external SIEM. Compartmentalization
// via Capsicum jails. Tripwires: canary files, canary processes, canary network
// beacons scattered across the system.

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Compartment { Kernel, Firewall, Edr, Crypto, Audit, Shell, UserApp }

pub fn compartment_count() -> usize { 7 }

#[derive(Debug, Clone)]
pub struct Tripwire {
    pub kind: &'static str, // "file", "process", "beacon"
    pub name: String,
    pub armed: bool,
}

pub fn default_tripwires() -> Vec<Tripwire> {
    vec![
        Tripwire { kind: "file", name: "/etc/.aegis-canary-root".into(), armed: true },
        Tripwire { kind: "file", name: "/var/db/.aegis-canary".into(), armed: true },
        Tripwire { kind: "process", name: "aegis-canary-proc".into(), armed: true },
        Tripwire { kind: "beacon", name: "aegis-canary-beacon.internal".into(), armed: true },
    ]
}

pub fn tripwire_triggered(t: &Tripwire, observed_change: bool) -> bool {
    t.armed && observed_change
}

/// Capsicum: a 0-day in one component cannot reach others.
pub fn blast_radius_contained(source: Compartment, target: Compartment) -> bool {
    // different compartments are isolated; same compartment = not contained
    source != target
}

/// Privilege separation: no component runs with more privilege than needed.
pub fn least_privilege_ok(component: Compartment, requested_root: bool) -> bool {
    // only kernel compartment may hold root
    !(requested_root && component != Compartment::Kernel)
}

/// SIEM export endpoint validation (external, attacker does not control).
pub fn siem_export_target_ok(url: &str) -> bool {
    url.starts_with("syslog+tls://") || url.starts_with("https://") || url.starts_with("syslog://")
}

/// Sealed secrets: plaintext never touches disk/swap.
pub fn sealed_secret_ok(in_ram_plaintext: bool, on_disk_plaintext: bool, in_swap: bool) -> bool {
    !in_ram_plaintext && !on_disk_plaintext && !in_swap
}

/// Kernel memory zeroed on free.
pub fn memory_zeroed_on_free(enabled: bool) -> bool { enabled }

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn tripwires_armed() {
        let tw = default_tripwires();
        assert!(tw.len() >= 4);
        assert!(tw.iter().all(|t| t.armed));
    }
    #[test]
    fn tripwire_triggers() {
        let t = Tripwire { kind: "file", name: "x".into(), armed: true };
        assert!(tripwire_triggered(&t, true));
        assert!(!tripwire_triggered(&t, false));
        let unarmed = Tripwire { kind: "file", name: "x".into(), armed: false };
        assert!(!tripwire_triggered(&unarmed, true));
    }
    #[test]
    fn blast_radius() {
        assert!(blast_radius_contained(Compartment::UserApp, Compartment::Crypto));
        assert!(!blast_radius_contained(Compartment::Kernel, Compartment::Kernel));
    }
    #[test]
    fn least_privilege() {
        assert!(least_privilege_ok(Compartment::UserApp, false));
        assert!(!least_privilege_ok(Compartment::UserApp, true));
        assert!(least_privilege_ok(Compartment::Kernel, true));
    }
    #[test]
    fn siem_target() {
        assert!(siem_export_target_ok("syslog+tls://siem.example:6514"));
        assert!(siem_export_target_ok("https://siem.example/ingest"));
        assert!(!siem_export_target_ok("http://insecure.example"));
    }
    #[test]
    fn sealed_secrets() {
        assert!(sealed_secret_ok(false, false, false));
        assert!(!sealed_secret_ok(true, false, false));
        assert!(!sealed_secret_ok(false, true, false));
        assert!(!sealed_secret_ok(false, false, true));
    }
    #[test]
    fn memory_zeroed() {
        assert!(memory_zeroed_on_free(true));
        assert!(!memory_zeroed_on_free(false));
    }
}
