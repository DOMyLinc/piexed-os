#![forbid(unsafe_code)]
#![allow(dead_code)]
// AEGIS Core policy. Minimal parser (key = value), no deps.
#[derive(Debug, Clone)]
pub struct Policy {
    pub entropy_threshold: f64,
    pub rename_burst_window: u64,
    pub rename_burst_threshold: usize,
    pub canary_dirs: Vec<String>,
    pub incident_log: String,
}

impl Default for Policy {
    fn default() -> Self {
        Policy {
            entropy_threshold: 7.5,
            rename_burst_window: 10,
            rename_burst_threshold: 20,
            canary_dirs: vec!["/home".into(), "/tmp".into()],
            incident_log: "/var/log/aegis/incidents.jsonl".into(),
        }
    }
}

pub fn parse(text: &str) -> Policy {
    let mut p = Policy::default();
    for line in text.lines() {
        let line = line.trim();
        if line.is_empty() || line.starts_with('#') { continue; }
        let Some((k,v)) = line.split_once('=') else { continue; };
        let k = k.trim(); let v = v.trim();
        match k {
            "entropy_threshold" => if let Ok(x)=v.parse() { p.entropy_threshold=x; },
            "rename_burst_window" => if let Ok(x)=v.parse() { p.rename_burst_window=x; },
            "rename_burst_threshold" => if let Ok(x)=v.parse() { p.rename_burst_threshold=x; },
            "incident_log" => p.incident_log = v.to_string(),
            "canary_dir" => p.canary_dirs.push(v.to_string()),
            _ => {}
        }
    }
    p
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn default_ok() { let p = Policy::default(); assert!(p.entropy_threshold > 0.0); }
    #[test]
    fn parse_overrides() {
        let t = "entropy_threshold = 7.0\nrename_burst_threshold=5\ncanary_dir=/opt\n";
        let p = parse(t);
        assert!((p.entropy_threshold-7.0).abs()<1e-9);
        assert_eq!(p.rename_burst_threshold, 5);
        assert!(p.canary_dirs.contains(&"/opt".to_string()));
    }
}
