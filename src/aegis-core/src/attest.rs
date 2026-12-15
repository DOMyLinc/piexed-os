#![forbid(unsafe_code)]
// AEGIS Attest (fix for backdoor class #4: firmware/BIOS backdoor).
//
// TPM 2.0 measured boot: every firmware/loader/kernel stage extends a PCR.
// OS compares PCR values against a known-good signed reference. Mismatch ->
// refuse to unlock secrets + safe mode + loud alert. Firmware updates must be
// signed. Hardware-key boot unlock + memory encryption where available.

pub const PCR_COUNT: usize = 24;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AttestResult { Ok, PcrMismatch, ReferenceMissing, FirmwareUnsigned, SafeMode }

#[derive(Debug, Clone)]
pub struct AttestationReport {
    pub pcrs: Vec<[u8; 32]>,
    pub reference: Vec<[u8; 32]>,
    pub firmware_signed: bool,
    pub hardware_key_present: bool,
    pub memory_encryption: bool,
}

impl AttestationReport {
    pub fn verify_boot(&self) -> AttestResult {
        if self.reference.is_empty() || self.reference.len() != self.pcrs.len() {
            return AttestResult::ReferenceMissing;
        }
        for (a, b) in self.pcrs.iter().zip(self.reference.iter()) {
            if a != b { return AttestResult::PcrMismatch; }
        }
        if !self.firmware_signed {
            return AttestResult::FirmwareUnsigned;
        }
        AttestResult::Ok
    }

    /// If attestation fails, OS refuses to unlock secrets and enters safe mode.
    pub fn secrets_unlock_allowed(&self) -> bool {
        self.verify_boot() == AttestResult::Ok
    }

    pub fn should_enter_safe_mode(&self) -> bool {
        self.verify_boot() != AttestResult::Ok
    }
}

pub fn pcr_extend(prev: [u8; 32], data: &[u8]) -> [u8; 32] {
    // SHA-256(prev || data) — modeled locally; real impl uses TPM extend.
    let mut buf = Vec::with_capacity(32 + data.len());
    buf.extend_from_slice(&prev);
    buf.extend_from_slice(data);
    crate::incident::sha256(&buf)
}

pub fn firmware_update_allowed(signed_by_vendor: bool, signature_valid: bool) -> bool {
    signed_by_vendor && signature_valid
}

pub fn bios_secure_boot_enforced(enabled: bool, password_set: bool) -> bool {
    enabled && password_set
}

pub fn memory_encryption_supported(arch: &str) -> bool {
    matches!(arch, "amd64-sme" | "amd64-sev" | "intel-tme" | "arm-cc" )
}

#[cfg(test)]
mod tests {
    use super::*;
    fn good_report() -> AttestationReport {
        let p = [7u8; 32];
        AttestationReport {
            pcrs: vec![p; 4],
            reference: vec![p; 4],
            firmware_signed: true,
            hardware_key_present: true,
            memory_encryption: true,
        }
    }
    #[test]
    fn good_attestation_ok() {
        let r = good_report();
        assert_eq!(r.verify_boot(), AttestResult::Ok);
        assert!(r.secrets_unlock_allowed());
        assert!(!r.should_enter_safe_mode());
    }
    #[test]
    fn pcr_mismatch_locks() {
        let mut r = good_report();
        r.pcrs[0][0] = 9;
        assert_eq!(r.verify_boot(), AttestResult::PcrMismatch);
        assert!(!r.secrets_unlock_allowed());
        assert!(r.should_enter_safe_mode());
    }
    #[test]
    fn reference_missing() {
        let mut r = good_report();
        r.reference.clear();
        assert_eq!(r.verify_boot(), AttestResult::ReferenceMissing);
    }
    #[test]
    fn unsigned_firmware_refused() {
        let mut r = good_report();
        r.firmware_signed = false;
        assert_eq!(r.verify_boot(), AttestResult::FirmwareUnsigned);
    }
    #[test]
    fn firmware_update_requires_sig() {
        assert!(firmware_update_allowed(true, true));
        assert!(!firmware_update_allowed(true, false));
        assert!(!firmware_update_allowed(false, true));
    }
    #[test]
    fn bios_requires_password() {
        assert!(bios_secure_boot_enforced(true, true));
        assert!(!bios_secure_boot_enforced(true, false));
        assert!(!bios_secure_boot_enforced(false, true));
    }
    #[test]
    fn memory_encryption_arch() {
        assert!(memory_encryption_supported("amd64-sev"));
        assert!(!memory_encryption_supported("generic"));
    }
    #[test]
    fn pcr_extend_changes() {
        let p = [0u8;32];
        let q = pcr_extend(p, b"stage1");
        assert_ne!(q, p);
    }
}
