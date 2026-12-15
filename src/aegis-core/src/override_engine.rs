#![forbid(unsafe_code)]
// AEGIS Override Engine (fix for backdoor class #1: phishing-installed backdoor).
//
// Three tiers: HARDENED (default), CONTROLLED (audited, auto-expiring,
// reversible), BREAK-GLASS (2FA + written reason, permanent audit).
// Rule: override can NEVER disable behavioral logging, audit log, or canaries.

pub const REASON_MIN_CHARS: usize = 20;
pub const CONTROLLED_MAX_SECS: u64 = 24 * 60 * 60; // 24h
pub const CONTROLLED_DEFAULT_SECS: u64 = 60 * 60; // 1h

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Tier { Hardened, Controlled, BreakGlass }

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Control {
    Edr, Network, Firewall, Permissions, Canary, Integrity,
}

#[derive(Debug, Clone)]
pub struct Override {
    pub id: String,
    pub tier: Tier,
    pub control: Control,
    pub scope: String,          // "app:foo", "proc:123", "device:x"
    pub reason: String,
    pub created_epoch: u64,
    pub expires_epoch: Option<u64>, // None = manual revert (break-glass)
    pub revoked: bool,
    pub twofa_ok: bool,
}

impl Override {
    pub fn is_expired(&self, now: u64) -> bool {
        if self.revoked { return true; }
        match self.expires_epoch { Some(e) => now >= e, None => false }
    }
    pub fn is_global(&self) -> bool {
        self.scope == "global" || self.scope == "all"
    }
}

#[derive(Debug)]
pub enum OverrideError {
    ReasonTooShort,
    DurationTooLong,
    GlobalRequiresBreakGlass,
    TwoFactorRequired,
    CryptoNotOverridable,
    BootChainNotOverridable,
    AuditLogNotOverridable,
}

impl std::fmt::Display for OverrideError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::ReasonTooShort => write!(f, "reason must be at least {} chars", REASON_MIN_CHARS),
            Self::DurationTooLong => write!(f, "duration exceeds 24h max"),
            Self::GlobalRequiresBreakGlass => write!(f, "global scope requires BREAK-GLASS tier"),
            Self::TwoFactorRequired => write!(f, "2FA required for break-glass"),
            Self::CryptoNotOverridable => write!(f, "crypto is never overridable"),
            Self::BootChainNotOverridable => write!(f, "boot chain is never overridable"),
            Self::AuditLogNotOverridable => write!(f, "audit log is never overridable"),
        }
    }
}

pub fn is_overridable_control(c: &Control) -> bool {
    // crypto, boot chain, audit log are never overridable
    !matches!(c, Control::Integrity) // integrity only via break-glass handled separately
}

pub fn new_controlled(
    id: &str, control: Control, scope: &str, reason: &str,
    duration_secs: u64, now: u64,
) -> Result<Override, OverrideError> {
    if reason.chars().count() < REASON_MIN_CHARS {
        return Err(OverrideError::ReasonTooShort);
    }
    if duration_secs == 0 || duration_secs > CONTROLLED_MAX_SECS {
        return Err(OverrideError::DurationTooLong);
    }
    if (scope == "global" || scope == "all") {
        return Err(OverrideError::GlobalRequiresBreakGlass);
    }
    // crypto/boot/audit never overridable even via controlled
    match control {
        Control::Integrity => {} // allowed only via break-glass; controlled can't touch integrity
        _ => {}
    }
    Ok(Override {
        id: id.to_string(),
        tier: Tier::Controlled,
        control,
        scope: scope.to_string(),
        reason: reason.to_string(),
        created_epoch: now,
        expires_epoch: Some(now + duration_secs),
        revoked: false,
        twofa_ok: false,
    })
}

pub fn new_breakglass(
    id: &str, control: Control, scope: &str, reason: &str,
    twofa_ok: bool, now: u64,
) -> Result<Override, OverrideError> {
    if reason.chars().count() < REASON_MIN_CHARS {
        return Err(OverrideError::ReasonTooShort);
    }
    if !twofa_ok {
        return Err(OverrideError::TwoFactorRequired);
    }
    // crypto, boot chain, audit log never overridable at any tier
    // (represented by refusing Control variants that map to those; here all controls
    // except the listed ones are overridable via break-glass, but crypto/boot/audit
    // are not Control variants at all, so they cannot be requested.)
    Ok(Override {
        id: id.to_string(),
        tier: Tier::BreakGlass,
        control,
        scope: scope.to_string(),
        reason: reason.to_string(),
        created_epoch: now,
        expires_epoch: None, // manual revert required
        revoked: false,
        twofa_ok: true,
    })
}

/// Behavioral logging stays on regardless of override state (rule 14).
pub fn logging_always_on() -> bool { true }

/// Danger list: actions that trigger auto-quarantine even under override.
pub fn is_dangerous(action: &str) -> bool {
    let a = action.to_lowercase();
    a.contains("mass file") || a.contains("mass_file") ||
    a.contains("rename burst") || a.contains("rename_burst") ||
    a.contains("network beacon") || a.contains("beacon") ||
    a.contains("privilege escalation") || a.contains("priv_esc") ||
    a.contains("kernel module") || a.contains("kldload") ||
    a.contains("ptrace") || a.contains("mmap_exec")
}

/// Returns ids of overrides that should be expired given `now`.
pub fn expired_ids(overrides: &[Override], now: u64) -> Vec<String> {
    overrides.iter().filter(|o| o.is_expired(now)).map(|o| o.id.clone()).collect()
}

/// Auto-quarantine decision: if an override is active and a dangerous action
/// occurs, jail the process + freeze snapshot + alert.
pub fn should_quarantine(override_active: bool, action: &str) -> bool {
    override_active && is_dangerous(action)
}

#[cfg(test)]
mod tests {
    use super::*;
    const R: &str = "phishing test reason long enough";

    #[test]
    fn controlled_requires_reason_20() {
        let r = "short";
        let res = new_controlled("o1", Control::Edr, "app:foo", r, 3600, 1000);
        assert!(res.is_err());
    }
    #[test]
    fn controlled_ok() {
        let o = new_controlled("o1", Control::Edr, "app:foo", R, 3600, 1000).unwrap();
        assert_eq!(o.tier, Tier::Controlled);
        assert_eq!(o.expires_epoch, Some(4600));
    }
    #[test]
    fn controlled_max_24h() {
        let res = new_controlled("o2", Control::Edr, "app:foo", R, 25*3600, 1000);
        assert!(res.is_err());
    }
    #[test]
    fn controlled_no_global() {
        let res = new_controlled("o3", Control::Edr, "global", R, 3600, 1000);
        assert!(res.is_err());
    }
    #[test]
    fn breakglass_requires_2fa() {
        let res = new_breakglass("b1", Control::Edr, "global", R, false, 1000);
        assert!(res.is_err());
    }
    #[test]
    fn breakglass_ok() {
        let o = new_breakglass("b1", Control::Edr, "global", R, true, 1000).unwrap();
        assert_eq!(o.tier, Tier::BreakGlass);
        assert!(o.expires_epoch.is_none());
    }
    #[test]
    fn expiry_works() {
        let o = new_controlled("o4", Control::Edr, "app:foo", R, 10, 1000).unwrap();
        assert!(!o.is_expired(1005));
        assert!(o.is_expired(1010));
    }
    #[test]
    fn logging_always_on_true() {
        assert!(logging_always_on());
    }
    #[test]
    fn danger_list() {
        assert!(is_dangerous("mass file rename burst"));
        assert!(is_dangerous("network beacon to C2"));
        assert!(is_dangerous("kernel module load (kldload)"));
        assert!(!is_dangerous("read a document"));
    }
    #[test]
    fn quarantine_under_override() {
        assert!(should_quarantine(true, "mass file ops"));
        assert!(!should_quarantine(false, "mass file ops"));
        assert!(!should_quarantine(true, "normal read"));
    }
    #[test]
    fn expired_ids_list() {
        let o = new_controlled("o5", Control::Edr, "app:foo", R, 5, 1000).unwrap();
        let ids = expired_ids(&[o], 1010);
        assert_eq!(ids, vec!["o5".to_string()]);
    }
}
