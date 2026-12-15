#![forbid(unsafe_code)]
// AEGIS Code Integrity (fix for backdoor class #5: bugs in our own code).
//
// Rust-first with forbid(unsafe_code); unsafe requires written justification +
// dual human review. Mandatory fuzzing (1e9 execs, 0 crashes). Formal
// verification for crypto. Static analysis gate. Dependency audit (cargo-vet).
// Minimalism + human review of security path.

pub const FUZZ_MIN_EXECS: u64 = 1_000_000_000;
pub const STATIC_ANALYSIS_MAX_WARNINGS: usize = 0;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum GateResult { Pass, Fail }

#[derive(Debug, Clone)]
pub struct CodeIntegrityReport {
    pub forbid_unsafe: bool,
    pub unsafe_blocks_justified: bool,
    pub fuzz_execs: u64,
    pub fuzz_crashes: usize,
    pub static_warnings: usize,
    pub cargo_audit_clean: bool,
    pub cargo_vet_clean: bool,
    pub human_review_signoff: bool,
    pub redteam_signoff: bool,
}

impl CodeIntegrityReport {
    pub fn fuzz_gate(&self) -> GateResult {
        if self.fuzz_execs >= FUZZ_MIN_EXECS && self.fuzz_crashes == 0 {
            GateResult::Pass
        } else {
            GateResult::Fail
        }
    }
    pub fn static_gate(&self) -> GateResult {
        if self.static_warnings <= STATIC_ANALYSIS_MAX_WARNINGS { GateResult::Pass } else { GateResult::Fail }
    }
    pub fn overall(&self) -> GateResult {
        if self.forbid_unsafe
            && self.unsafe_blocks_justified
            && self.fuzz_gate() == GateResult::Pass
            && self.static_gate() == GateResult::Pass
            && self.cargo_audit_clean
            && self.cargo_vet_clean
            && self.human_review_signoff
            && self.redteam_signoff
        {
            GateResult::Pass
        } else {
            GateResult::Fail
        }
    }
}

/// Detects presence of `unsafe` keyword in source text (rough heuristic).
pub fn has_unsafe(src: &str) -> bool {
    // strip line comments
    for line in src.lines() {
        let code = line.split("//").next().unwrap_or("");
        if code.contains("unsafe") { return true; }
    }
    false
}

/// forbid(unsafe_code) directive present?
pub fn has_forbid_unsafe(src: &str) -> bool {
    src.contains("#![forbid(unsafe_code)]")
}

/// Minimalism: security path line budget check (advisory).
pub fn within_line_budget(lines: usize, budget: usize) -> bool {
    lines <= budget
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn fuzz_gate_pass() {
        let r = CodeIntegrityReport {
            forbid_unsafe: true, unsafe_blocks_justified: true,
            fuzz_execs: 1_000_000_000, fuzz_crashes: 0,
            static_warnings: 0, cargo_audit_clean: true, cargo_vet_clean: true,
            human_review_signoff: true, redteam_signoff: true,
        };
        assert_eq!(r.fuzz_gate(), GateResult::Pass);
        assert_eq!(r.overall(), GateResult::Pass);
    }
    #[test]
    fn fuzz_gate_fail_crashes() {
        let r = CodeIntegrityReport {
            forbid_unsafe: true, unsafe_blocks_justified: true,
            fuzz_execs: 1_000_000_000, fuzz_crashes: 1,
            static_warnings: 0, cargo_audit_clean: true, cargo_vet_clean: true,
            human_review_signoff: true, redteam_signoff: true,
        };
        assert_eq!(r.fuzz_gate(), GateResult::Fail);
        assert_eq!(r.overall(), GateResult::Fail);
    }
    #[test]
    fn fuzz_gate_fail_execs() {
        let r = CodeIntegrityReport {
            forbid_unsafe: true, unsafe_blocks_justified: true,
            fuzz_execs: 100, fuzz_crashes: 0,
            static_warnings: 0, cargo_audit_clean: true, cargo_vet_clean: true,
            human_review_signoff: true, redteam_signoff: true,
        };
        assert_eq!(r.fuzz_gate(), GateResult::Fail);
    }
    #[test]
    fn static_gate() {
        let r = CodeIntegrityReport {
            forbid_unsafe: true, unsafe_blocks_justified: true,
            fuzz_execs: 1_000_000_000, fuzz_crashes: 0,
            static_warnings: 1, cargo_audit_clean: true, cargo_vet_clean: true,
            human_review_signoff: true, redteam_signoff: true,
        };
        assert_eq!(r.static_gate(), GateResult::Fail);
    }
    #[test]
    fn has_unsafe_detects() {
        assert!(has_unsafe("let x = unsafe { foo() };"));
        assert!(!has_unsafe("// unsafe comment only"));
        assert!(!has_unsafe("let x = 5;"));
    }
    #[test]
    fn has_forbid() {
        assert!(has_forbid_unsafe("#![forbid(unsafe_code)]\nfn main(){}"));
        assert!(!has_forbid_unsafe("fn main(){}"));
    }
    #[test]
    fn line_budget() {
        assert!(within_line_budget(100, 200));
        assert!(!within_line_budget(300, 200));
    }
}
