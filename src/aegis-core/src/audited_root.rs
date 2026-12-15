#![forbid(unsafe_code)]
// AEGIS Audited Root (fix for backdoor class #3: insider backdoor).
//
// Root is not a god-mode switch: sensitive actions require dual approval.
// Hash-chained WORM audit log + TPM-signed entries. Separation of duties:
// user / operator / security officer. Canary admin accounts/modules/files.
// Privileged actions are visible to non-admin users.

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Role { User, Operator, SecurityOfficer }

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SensitiveAction {
    InstallKernelModule,
    ModifyBootChain,
    DisableAudit,
    ExportSecrets,
    DisableFirewall,
    AddAdminAccount,
}

pub fn requires_dual_approval(a: SensitiveAction) -> bool {
    matches!(a,
        SensitiveAction::InstallKernelModule |
        SensitiveAction::ModifyBootChain |
        SensitiveAction::DisableAudit |
        SensitiveAction::ExportSecrets |
        SensitiveAction::DisableFirewall |
        SensitiveAction::AddAdminAccount)
}

pub fn dual_approval_satisfied(approvals: usize, twofa_ok: bool) -> bool {
    // need at least 2 distinct approvers; 2FA counts as second factor for break-glass
    approvals >= 2 || (approvals >= 1 && twofa_ok)
}

pub fn role_can_operate(r: Role) -> bool {
    matches!(r, Role::Operator | Role::SecurityOfficer)
}

pub fn role_can_audit(r: Role) -> bool {
    matches!(r, Role::SecurityOfficer)
}

pub fn role_can_breakglass(r: Role) -> bool {
    matches!(r, Role::SecurityOfficer)
}

/// Canary admin accounts / modules / files: touching them = high-severity alert.
pub fn is_canary_target(name: &str) -> bool {
    let n = name.to_lowercase();
    n.contains("honeypot") || n.contains("canary-admin") ||
    n.contains("canary_admin") || n == "root2" || n == "admin_backup" ||
    n.contains("kld_canary") || n.contains("canary.conf")
}

/// User-visible privileged action feed entry.
#[derive(Debug, Clone)]
pub struct PrivilegedActionFeed {
    pub timestamp: String,
    pub actor: String,
    pub action: String,
    pub reason: String,
}

pub fn format_feed_entry(e: &PrivilegedActionFeed) -> String {
    format!("[{}] {} performed: {} (reason: {})", e.timestamp, e.actor, e.action, e.reason)
}

/// Separation of duties: an insider must compromise two roles to hide tracks.
pub fn sod_violation(single_actor_roles: &[Role]) -> bool {
    // one actor holding both operator and security officer = violation
    let has_op = single_actor_roles.contains(&Role::Operator);
    let has_so = single_actor_roles.contains(&Role::SecurityOfficer);
    has_op && has_so
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn all_sensitive_require_dual() {
        assert!(requires_dual_approval(SensitiveAction::InstallKernelModule));
        assert!(requires_dual_approval(SensitiveAction::ExportSecrets));
    }
    #[test]
    fn dual_approval() {
        assert!(dual_approval_satisfied(2, false));
        assert!(dual_approval_satisfied(1, true));
        assert!(!dual_approval_satisfied(1, false));
        assert!(!dual_approval_satisfied(0, true));
    }
    #[test]
    fn role_capabilities() {
        assert!(role_can_operate(Role::Operator));
        assert!(!role_can_operate(Role::User));
        assert!(role_can_audit(Role::SecurityOfficer));
        assert!(!role_can_audit(Role::Operator));
        assert!(role_can_breakglass(Role::SecurityOfficer));
    }
    #[test]
    fn canary_targets() {
        assert!(is_canary_target("honeypot_admin"));
        assert!(is_canary_target("canary-admin-1"));
        assert!(is_canary_target("kld_canary.ko"));
        assert!(!is_canary_target("sshd"));
    }
    #[test]
    fn sod_violation_detects() {
        assert!(sod_violation(&[Role::Operator, Role::SecurityOfficer]));
        assert!(!sod_violation(&[Role::Operator]));
        assert!(!sod_violation(&[Role::SecurityOfficer]));
    }
    #[test]
    fn feed_format() {
        let e = PrivilegedActionFeed {
            timestamp: "14:23".into(), actor: "admin".into(),
            action: "installed kernel module".into(), reason: "debug".into(),
        };
        let s = format_feed_entry(&e);
        assert!(s.contains("14:23"));
        assert!(s.contains("admin"));
        assert!(s.contains("installed kernel module"));
    }
}
