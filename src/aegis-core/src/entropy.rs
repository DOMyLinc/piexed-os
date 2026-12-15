#![forbid(unsafe_code)]
#![allow(dead_code)]
// Shannon entropy helpers used by the ransomware shield.
pub fn shannon(data: &[u8]) -> f64 {
    if data.is_empty() { return 0.0; }
    let mut counts = [0usize; 256];
    for &b in data { counts[b as usize] += 1; }
    let n = data.len() as f64;
    let mut h = 0.0f64;
    for &c in counts.iter() {
        if c == 0 { continue; }
        let p = c as f64 / n;
        h -= p * p.log2();
    }
    h
}

pub fn is_high_entropy(data: &[u8], threshold: f64) -> bool {
    shannon(data) >= threshold
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn empty_zero() { assert_eq!(shannon(&[]), 0.0); }
    #[test]
    fn uniform_low() {
        // all same byte -> entropy 0
        let v = vec![0u8; 1000];
        assert!(shannon(&v) < 0.001);
    }
    #[test]
    fn random_high() {
        // pseudo-random-ish bytes
        let v: Vec<u8> = (0..=255).cycle().take(4096).collect();
        assert!(shannon(&v) > 7.9);
    }
    #[test]
    fn threshold() {
        let v = vec![0u8; 100];
        assert!(!is_high_entropy(&v, 7.0));
    }
}
