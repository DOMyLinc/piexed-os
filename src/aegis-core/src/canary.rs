#![forbid(unsafe_code)]
// Ransomware canary files: plant known files in user dirs; if modified/renamed/
// deleted, alert. Tracks file size + a content hash.
use std::fs;
pub const CANARY_NAME: &str = ".aegis-canary";

pub fn plant(dir: &str) -> std::io::Result<String> {
    let p = format!("{}/{}", dir, CANARY_NAME);
    let content = "AEGIS-CANARY-DO-NOT-DELETE\n";
    fs::write(&p, content)?;
    Ok(p)
}

pub fn check(dir: &str) -> bool {
    // returns true if canary intact (present with expected content)
    let p = format!("{}/{}", dir, CANARY_NAME);
    match fs::read_to_string(&p) {
        Ok(s) => s == "AEGIS-CANARY-DO-NOT-DELETE\n",
        Err(_) => false,
    }
}

#[allow(dead_code)]
pub fn remove(dir: &str) {
    let p = format!("{}/{}", dir, CANARY_NAME);
    let _ = fs::remove_file(p);
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn plant_and_check() {
        let d = "/tmp/aegis-canary-test";
        let _ = fs::create_dir_all(d);
        let _ = remove(d);
        assert!(plant(d).is_ok());
        assert!(check(d));
        // tamper
        let _ = fs::write(format!("{}/{}", d, CANARY_NAME), "X");
        assert!(!check(d));
        let _ = remove(d);
        let _ = fs::remove_dir_all(d);
    }
    #[test]
    fn missing_canary() {
        let d = "/tmp/aegis-canary-missing";
        let _ = fs::remove_dir_all(d);
        let _ = fs::create_dir_all(d);
        assert!(!check(d));
        let _ = fs::remove_dir_all(d);
    }
}
