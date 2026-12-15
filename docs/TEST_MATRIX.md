# AEGIS-OS v5 Test Matrix (honest status)

Version 9.1.0 · v5 · Built and engineered by Piexed Inc Core Engineer.

Status values:

- **PASS** — observed in this repository (Linux sandbox).
- **CONFIG** — config/file validation passed; runtime not run.
- **NOT RUN** — requires FreeBSD hardware or external service.
- **FAIL** — observed failure.

This repository runs on Linux. It cannot boot FreeBSD, load pf, start jails,
use a TPM, or enroll phones. We mark those NOT RUN rather than claim a pass.

---

## 1. What runs in this repo (PASS)

| Test | Command | Result |
|---|---|---|
| aegis-core unit tests | `cd src/aegis-core && cargo test` | PASS 56/56 |
| piexed-fw unit tests | `cd src/piexed-fw && cargo test` | PASS 17/17 |
| aegis-behavior unit tests | `cd src/aegis-behavior && cargo test` | PASS 12/12 |
| aegis-crypt build | `cd src/aegis-crypt && cargo build --release` | PASS |
| behavioral replay | `aegis-behavior replay tests/behavior-events.log` | PASS 6 alerts |
| shell syntax | `make test` (`sh -n` on scripts) | PASS |
| v5 deliverables | `make verify-v5` | PASS (see note) |
| profile config completeness | `aegis-profile-setup.sh --check <p>` | PASS x4 |
| JSON configs | `aegis-v5-verify.sh` | PASS |
| Wazuh rules XML | `aegis-v5-verify.sh` | PASS |
| preview JS | `node --check` (extracted) | PASS |
| cloud files present | `make verify-v5` | PASS (config only) |
| cloud bundle script syntax | `sh -n scripts/cloud-bundle.sh` | PASS |
| cloud bootstrap script syntax | `sh -n scripts/cloud-bootstrap.sh` | PASS |
| AWS Terraform validate | `terraform init -backend=false && terraform validate` | PASS (no AWS account) |
| cloud-init YAML parse | render template + `yaml.safe_load` | PASS (no cloud) |

Note: `make verify-v5` needs the behavioral binary built. Run
`make build-rust` first.

---

## 2. Per-profile test matrix

### 2.1 AEGIS-Pi

| Test | Pass criteria | Status |
|---|---|---|
| Boot on Pi 4 | console login, no panic | NOT RUN |
| Boot on Pi 5 | console login, no panic | NOT RUN |
| U-Boot verified boot | unsigned kernel refused | NOT RUN |
| Pi OTP attestation | attestation matches reference | NOT RUN |
| pf default deny | external scan shows only 22 | NOT RUN |
| Wazuh agent | manager shows agent Active | NOT RUN |
| CrowdSec | manual ban lands in pf table | NOT RUN |
| YARA + ClamAV | sample detected and quarantined | NOT RUN |
| AIDE | changed file reported | NOT RUN |
| Idle RAM < 300 MB | `vmstat -H` | NOT RUN |
| Boot < 5 s | serial timestamp | NOT RUN |
| 24 h soak | no panic, stable memory | NOT RUN |

### 2.2 AEGIS-Desktop

| Test | Pass criteria | Status |
|---|---|---|
| Boot < 4 s | timestamp to desktop | NOT RUN |
| Idle RAM < 400 MB | `vmstat -H` | NOT RUN |
| Shield GUI all panels | every panel opens, no console error | NOT RUN (browser check incomplete) |
| FIDO2 login | key required, recovery works | NOT RUN |
| Jail isolation | jailed app cannot read `~/.ssh` | NOT RUN |
| Legit dev workflow | `cargo`, compiler, editor work | NOT RUN |
| Office workflow | documents open/save | NOT RUN |
| Browsing/video | browser + video playback | NOT RUN |

### 2.3 AEGIS-Server

| Test | Pass criteria | Status |
|---|---|---|
| Headless boot | no GUI, services up | NOT RUN |
| Web stack in jails | nginx + app reachable via proxy | NOT RUN |
| Suricata IDS | test rule fires in eve.json | NOT RUN |
| Suricata IPS | inline drop works | NOT RUN |
| Wazuh manager | aggregates agents | NOT RUN |
| Cloudflare Tunnel | no inbound port, hostname works | NOT RUN |
| 72 h soak + red-team | no drift, alerts correct | NOT RUN |
| DB in jail | PostgreSQL reachable only from app | NOT RUN |

### 2.4 AEGIS-Enterprise

| Test | Pass criteria | Status |
|---|---|---|
| Multi-node deploy | Ansible reaches hardened state | NOT RUN |
| Keycloak SSO | 3 roles log in | NOT RUN |
| Tenant isolation | A cannot read B dataset/jail/log | NOT RUN |
| Central Wazuh | all nodes + tenant groups report | NOT RUN |
| Audit export | chain verifies, WORM copy encrypted | NOT RUN |
| Break-glass | 2 approvers or FIDO2 + 20-char reason | CONFIG |
| 7-day soak | stable | NOT RUN |
| Terraform plan | skeleton plan validates | NOT RUN |

---

### 2.5 Cloud and containers

| Test | Pass criteria | Status |
|---|---|---|
| AWS EC2 amd64 boot | console login, no panic | NOT RUN (needs AWS account) |
| AWS EC2 arm64 boot | console login, no panic | NOT RUN (needs AWS account) |
| AWS SSM AMI lookup | parameter resolves to an AMI | NOT RUN (needs AWS account) |
| cloud-init bundle check | bad SHA-256 stops first boot | NOT RUN (needs AWS account) |
| AWS security group | no inbound rule by default | NOT RUN (needs AWS account) |
| EBS encryption | root volume encrypted | NOT RUN (needs AWS account) |
| IMDSv2 | http_tokens = required | NOT RUN (needs AWS account) |
| `pf` active after bootstrap | `pfctl -s info` reports enabled | NOT RUN (needs EC2) |
| external port scan | only declared ports answer | NOT RUN (needs EC2) |
| Cloudflare Tunnel from EC2 | no inbound 80/443, hostname works | NOT RUN (needs accounts) |
| Docker in bhyve Linux guest | container starts, host isolated | NOT RUN (needs FreeBSD) |
| Azure FreeBSD boot | console login | NOT RUN |
| GCP FreeBSD boot | console login | NOT RUN |

---

## 3. Cross-cutting gates

| Gate | Pass criteria | Status |
|---|---|---|
| Linux compat (20+) | `scripts/linuxulator-test.sh` PASS/FAIL table | NOT RUN (needs FreeBSD) |
| Android MDM enroll | device managed | NOT RUN (needs device) |
| iOS MDM enroll | device managed | NOT RUN (needs device) |
| Cloudflare Tunnel | tunnel + Access + WAF | NOT RUN (needs CF account) |
| Reproducible build | two builds identical | NOT RUN (needs FreeBSD) |
| SBOM + signature | SBOM present, signature verifies | CONFIG |
| Fuzzing 1e9 | 0 crashes | NOT RUN (CI job) |
| Supply-chain gate | vulnerable dep blocked | NOT RUN (CI job) |
| Honest limits | LIMITS.md covers hardware, supply chain, cold boot, DMA | PASS |

---

## 4. Evidence commands

```sh
# In this repo:
make test
make build-rust
make verify-v5

# On FreeBSD:
sh scripts/aegis-profile-setup.sh --check <profile>
sh scripts/phase1-verify.sh | tee output/phase1-evidence.txt
sh scripts/linuxulator-test.sh
aegis-core attest-check
aegis-behavior check
pfctl -s info
jls
```

Attach outputs to the release. A row changes from NOT RUN to PASS only when
the evidence file exists in `output/`.

---

## 5. Known gaps (do not hide)

- No real hardware test has been run for any profile in this repo.
- No Linuxulator test has been run; section 2 of `COMPAT_MATRIX.md` stays
  Untested until `linuxulator-test.sh` runs on FreeBSD.
- No MDM enrollment has been run; it needs real devices and APNs/Google.
- No Cloudflare account was used; the tunnel jail and configs are validated
  only by file checks.
- The Terraform provider is a skeleton; it compiles, it is not a full client.
- Fuzzing at 1e9 execs is a CI gate, not something this sandbox ran.
- No AWS, Azure, Google Cloud or Cloudflare account was used. The cloud
  Terraform and cloud-init files are checked as files, not executed.
- No Docker container was run on AEGIS. Native Docker is not supported, and
  the Linux bhyve guest path was not run.

If a claim has no evidence, it is not a pass.
