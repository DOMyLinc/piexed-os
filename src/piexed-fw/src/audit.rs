#![forbid(unsafe_code)]
//! Append-only audit log.
//!
//! One JSON object per line. Timestamps are Unix seconds, so the log needs no
//! locale and no clock format library. A hash chain and remote export plug in
//! at this layer later without changing callers.

use std::fs::OpenOptions;
use std::io::Write;
use std::path::Path;
use std::time::{SystemTime, UNIX_EPOCH};

pub fn now_epoch() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0)
}

fn escape(value: &str) -> String {
    let mut out = String::with_capacity(value.len());
    for ch in value.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

/// Write one event. Failures are reported to the caller, never swallowed, and
/// the daemon decides whether a missing audit record is fatal.
pub fn emit(path: &Path, event: &str, fields: &[(&str, &str)]) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)?;
    }
    let mut line = format!("{{\"ts\":{},\"event\":\"{}\"", now_epoch(), escape(event));
    for (key, value) in fields {
        line.push_str(&format!(",\"{}\":\"{}\"", escape(key), escape(value)));
    }
    line.push_str("}\n");
    let mut file = OpenOptions::new().create(true).append(true).open(path)?;
    file.write_all(line.as_bytes())?;
    file.sync_data()?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn escapes_control_characters() {
        assert_eq!(escape("a\"b\\c\n"), "a\\\"b\\\\c\\n");
        assert_eq!(escape("\u{1}"), "\\u0001");
    }

    #[test]
    fn appends_json_lines() {
        let path = std::env::temp_dir().join(format!(
            "piexed-fw-audit-{}-{}.jsonl",
            std::process::id(),
            now_epoch()
        ));
        emit(&path, "start", &[("zone", "wan"), ("note", "a\"b")]).unwrap();
        emit(&path, "reload", &[]).unwrap();
        let text = std::fs::read_to_string(&path).unwrap();
        let lines: Vec<&str> = text.lines().collect();
        assert_eq!(lines.len(), 2);
        assert!(lines[0].contains("\"event\":\"start\""));
        assert!(lines[0].contains("\"note\":\"a\\\"b\""));
        std::fs::remove_file(&path).ok();
    }
}
