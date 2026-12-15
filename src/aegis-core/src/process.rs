#![forbid(unsafe_code)]
#![allow(dead_code)]
// Process enumeration helpers. On Linux reads /proc. On other OSes returns
// empty (host-specific collectors plug in here). Cross-view diffing detects
// hidden processes: compare `ps`-style listing with a raw kernel walk.
use std::collections::BTreeSet;
use std::fs;

pub fn list_pids_proc() -> BTreeSet<u32> {
    let mut out = BTreeSet::new();
    if let Ok(rd) = fs::read_dir("/proc") {
        for e in rd.flatten() {
            if let Ok(n) = e.file_name().to_string_lossy().parse::<u32>() {
                out.insert(n);
            }
        }
    }
    out
}

pub fn hidden_pids(ps_view: &BTreeSet<u32>, kernel_view: &BTreeSet<u32>) -> Vec<u32> {
    // pids present in kernel walk but absent from ps view = hidden
    kernel_view.difference(ps_view).copied().collect()
}

#[derive(Default)]
pub struct RenameBurst {
    pub window_secs: u64,
    pub threshold: usize,
    counts: std::collections::BTreeMap<u64, usize>,
}

impl RenameBurst {
    pub fn new(window_secs: u64, threshold: usize) -> Self {
        RenameBurst { window_secs, threshold, counts: Default::default() }
    }
    // record an event at epoch second `t`; returns true if burst exceeded
    pub fn record(&mut self, t: u64) -> bool {
        // drop old
        let cutoff = t.saturating_sub(self.window_secs);
        self.counts.retain(|&k, _| k >= cutoff);
        *self.counts.entry(t).or_insert(0) += 1;
        let total: usize = self.counts.values().sum();
        total >= self.threshold
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn hidden_detects() {
        let ps: BTreeSet<u32> = [1,2,3].iter().copied().collect();
        let kw: BTreeSet<u32> = [1,2,3,999].iter().copied().collect();
        assert_eq!(hidden_pids(&ps, &kw), vec![999]);
    }
    #[test]
    fn burst_triggers() {
        let mut b = RenameBurst::new(10, 5);
        for t in 0..4 { assert!(!b.record(t)); }
        assert!(b.record(4));
    }
    #[test]
    fn burst_window_expires() {
        let mut b = RenameBurst::new(2, 3);
        assert!(!b.record(0));
        assert!(!b.record(1));
        // old events expire
        assert!(!b.record(10));
        assert!(!b.record(11));
        assert!(b.record(12));
    }
}
