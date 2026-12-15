#!/bin/sh
# AEGIS-OS v5 — Linuxulator compatibility test.
# Runs 30 Linux CLI tools and writes docs/LINUXULATOR_RESULTS.md.
# Run on a FreeBSD host with linux_enable=YES and linux_base-rl9 installed.
# Missing tools are SKIP, never PASS.

set -u
ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
OUT="${1:-$ROOT/docs/LINUXULATOR_RESULTS.md}"
L="/usr/compat/linux"
PASS=0; FAIL=0; SKIP=0
: > /tmp/aegis-linuxulator.tmp

run() {
  label="$1"; shift
  if ! command -v "$1" >/dev/null 2>&1 && [ ! -x "$L/bin/$1" ] && [ ! -x "$L/usr/bin/$1" ]; then
    printf '| %s | SKIP | tool not installed |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    SKIP=$((SKIP+1)); return
  fi
  if "$@" >/dev/null 2>&1; then
    printf '| %s | PASS | |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    PASS=$((PASS+1))
  else
    printf '| %s | FAIL | |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    FAIL=$((FAIL+1))
  fi
}

run_expect_fail() {
  label="$1"; shift
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '| %s | SKIP | not installed (expected fail) |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    SKIP=$((SKIP+1)); return
  fi
  if "$@" >/dev/null 2>&1; then
    printf '| %s | UNEXPECTED PASS | needs Linux kernel state |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    FAIL=$((FAIL+1))
  else
    printf '| %s | EXPECTED FAIL | documented limit |\n' "$label" >> /tmp/aegis-linuxulator.tmp
    PASS=$((PASS+1))
  fi
}

echo "=== Linuxulator test (FreeBSD host) ==="
if [ "$(uname -s)" != "FreeBSD" ]; then
  echo "ERROR: requires FreeBSD 14" >&2
  exit 1
fi
if [ ! -d "$L" ]; then
  echo "ERROR: $L missing. Install linux_base-rl9 and run 'service linux start'." >&2
  exit 1
fi

chroot "$L" /bin/bash -c 'echo ok' >/dev/null 2>&1 || {
  echo "ERROR: Linuxulator ABI not working" >&2; exit 1; }

run "bash" "$L/bin/bash" -c 'echo ok'
run "coreutils ls/cat/cp" "$L/bin/ls" /
run "grep" "$L/bin/grep" --version
run "sed" "$L/bin/sed" --version
run "awk" "$L/bin/awk" --version
run "curl" "$L/bin/curl" --version
run "wget" "$L/bin/wget" --version
run "git" "$L/usr/bin/git" --version
run "openssl" "$L/usr/bin/openssl" version
run "python3" "$L/usr/bin/python3" -c 'print(1+1)'
run "node" "$L/usr/bin/node" -e 'console.log(1+1)'
run "npm" "$L/usr/bin/npm" --version
run "php" "$L/usr/bin/php" -v
run "ruby" "$L/usr/bin/ruby" -e 'puts 1+1'
run "java" "$L/usr/bin/java" -version
run "go" "$L/usr/local/go/bin/go" version
run "cargo" "$L/root/.cargo/bin/cargo" --version
run "gcc" "$L/usr/bin/gcc" --version
run "make" "$L/usr/bin/make" --version
run "cmake" "$L/usr/bin/cmake" --version
run "rsync" "$L/usr/bin/rsync" --version
run "sqlite3" "$L/usr/bin/sqlite3" :memory: 'select 1;'
run "jq" "$L/usr/bin/jq" --version
run "nmap" "$L/usr/bin/nmap" --version
run "tcpdump" "$L/usr/bin/tcpdump" --version
run "htop" "$L/usr/bin/htop" --version
run "ffmpeg" "$L/usr/bin/ffmpeg" -version

run_expect_fail "apt" "$L/usr/bin/apt" --version
run_expect_fail "dpkg" "$L/usr/bin/dpkg" --version
run_expect_fail "yum" "$L/usr/bin/yum" --version
run_expect_fail "dnf" "$L/usr/bin/dnf" --version
run_expect_fail "rpm" "$L/usr/bin/rpm" --version
run_expect_fail "systemctl" "$L/usr/bin/systemctl" --version

{
  echo "# Linuxulator Test Results"
  echo
  echo "Generated: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Host: $(uname -a)"
  echo
  echo "| Tool | Result | Note |"
  echo "|---|---|---|"
  cat /tmp/aegis-linuxulator.tmp
  echo
  echo "Summary: PASS=$PASS FAIL=$FAIL SKIP=$SKIP"
  echo
  echo "A result of UNEXPECTED PASS on apt/dpkg/yum/dnf/rpm/systemctl means the"
  echo "documented limit in docs/COMPAT_MATRIX.md must be re-checked."
} > "$OUT"

echo "PASS=$PASS FAIL=$FAIL SKIP=$SKIP"
echo "written: $OUT"
[ "$FAIL" -eq 0 ]
