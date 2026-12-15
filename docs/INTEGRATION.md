# Security Tool Integration — the 15-tool stack

Version 9.1.0 · v5 · Built and engineered by Piexed Inc Core Engineer.

Every tool has six things: install method, jail config, pf rules, Wazuh
integration, a Shield panel, and a test. This document is the index. The
working configs are under `config/`.

Profile key: **Pi** = AEGIS-Pi, **D** = Desktop, **S** = Server,
**E** = Enterprise. `yes` = enabled, `opt` = optional, `—` = not shipped.

---

## 1. Stack overview

| # | Tool | Role | Pi | D | S | E | Config |
|---|---|---|---|---|---|---|---|
| 1 | pf | firewall | yes | yes | yes | yes | `config/pf/` |
| 2 | Capsicum + jails + rctl | isolation | yes | yes | yes | yes | `config/jails/` |
| 3 | TPM2-TSS / tpm2-tools | measured boot | Pi OTP | yes | yes | yes | `config/tpm/` |
| 4 | YARA-X + ClamAV | malware | yes | yes | yes | yes | `config/yara/`, `config/clamav/` |
| 5 | AIDE | file integrity | yes | yes | yes | yes | `config/aide/` |
| 6 | Wazuh | HIDS/SIEM | agent | agent | agent+mgr | agent+mgr | `config/wazuh/` |
| 7 | osquery | endpoint queries | yes | yes | yes | yes | `config/osquery/` |
| 8 | CrowdSec | IP reputation | yes | yes | yes | yes | `config/crowdsec/` |
| 9 | fail2ban | auto-ban | yes | yes | yes | yes | `config/fail2ban/` |
| 10 | Suricata | IDS/IPS | — | IDS | IDS/IPS | IDS/IPS | `config/suricata/` |
| 11 | LibreSSL + libsodium + Ring | crypto | yes | yes | yes | yes | `src/aegis-crypt/` |
| 12 | FIDO2 / libfido2 | hardware auth | opt | yes | yes | yes | `config/pam/` (in role) |
| 13 | Sigstore / cosign | signing | CI | CI | yes | yes | `scripts/build-freebsd.sh` |
| 14 | cargo-audit / vet / Trivy / Syft | supply chain | CI | CI | CI | CI | `.github/workflows/` |
| 15 | AFL++ / cargo-fuzz | fuzzing | CI | CI | CI | CI | `docs/BUILD.md` |

Plus: `aegis-behavior` (dtrace + OpenBSM + MACF), the FreeBSD Falco
equivalent. See `docs/BEHAVIORAL_ENGINE.md`.

---

## 2. Per-tool details

### 2.1 pf — firewall

- **Install**: base system. `sysrc pf_enable=YES`.
- **Jail**: pf runs on the host, not in a jail.
- **Rules**: `config/pf/pf.conf.<profile>`. Default deny, rate limits,
  syncookies, GeoIP table, CrowdSec table, tarpit, admin nets.
- **Wazuh**: pf log is read from `/var/log/pflog` (or `tcpdump -ttt -r`).
- **Panel**: Shield → Firewall.
- **Test**: `pfctl -s info`, `pfctl -sr | grep block`; external nmap shows no
  unexpected port.
- **Limit**: pf cannot inspect TLS payload. Suricata/Zeek handle that where
  deployed.

### 2.2 Capsicum + jails + rctl

- **Install**: base system (`jail`, `rctl`).
- **Jail**: `config/jails/jail.conf`; every daemon gets its own stanza.
  Enterprise tenant template: `config/jails/tenant-jail.template`.
- **Rules**: each jail gets its own vnet and pf rule. No host ports.
- **Wazuh**: jail logs via localfile; AIDE covers jail configs.
- **Panel**: Shield → App Permissions / Profiles.
- **Test**: `jls`, `jexec <j> ps aux`, `rctl -u jail:<j>`; a jailed app cannot
  read host `/etc/master.passwd`.
- **Limit**: a jail is not a VM. A kernel bug can cross jails. Use bhyve for
  hostile code.

### 2.3 TPM2-TSS + tpm2-tools

- **Install**: `pkg install tpm2-tools tpm2-tss`; `config/tpm/attest-policy.txt`.
- **Jail**: host-level. TPM device is not exposed to jails.
- **pf**: none.
- **Wazuh**: attest result is written to the audit log; Wazuh rule fires.
- **Panel**: Shield → Attest.
- **Test**: `aegis-core attest-check`; PCR read; secrets sealed to PCRs
  0,1,2,4,7.
- **Limit**: firmware below the TPM root of trust can lie. Pi uses OTP +
  U-Boot instead of TPM. See `docs/LIMITS.md`.

### 2.4 YARA-X + ClamAV

- **Install**: `pkg install yara clamav`; `config/yara/aegis_rules.yar`,
  `config/clamav/freshclam.conf`.
- **Jail**: scanner service in its own jail, read-only mounts of scan paths.
- **pf**: quarantine host has no network.
- **Wazuh**: JSON alerts to `/var/log/aegis/incidents.jsonl`.
- **Panel**: Shield → Threats.
- **Test**: `yara -r /usr/local/etc/yara/aegis_rules.yar <sample>`;
  `clamscan --infected /tmp`.
- **Limit**: signatures only catch known malware. Behavioral engine covers the
  rest.

### 2.5 AIDE

- **Install**: `pkg install aide`; `config/aide/aide.conf`.
- **Jail**: host-level scan, read-only.
- **pf**: none.
- **Wazuh**: `/var/log/aide/aide.log` localfile.
- **Panel**: Shield → Integrity.
- **Test**: `aide -i` then `aide -C`; a modified file reports a diff.
- **Limit**: the baseline must be refreshed after signed updates.

### 2.6 Wazuh

- **Install**: `pkg install wazuh-agent wazuh-manager`; configs in
  `config/wazuh/`.
- **Jail**: `wazuh-agent` and `wazuh-manager` jails.
- **pf**: agents to manager 1514/1515 from LAN only.
- **Wazuh**: it is the SIEM. Manager aggregates agents and tenants.
- **Panel**: Shield → Dashboard / Threats / Incident Log.
- **Test**: agent shows `Active` on the manager; a test alert appears.
- **Limit**: the manager is a high-value target. Harden it, back up its keys.

### 2.7 osquery

- **Install**: `pkg install osquery`; `config/osquery/osquery.conf`.
- **Jail**: own jail; queries run read-only.
- **pf**: none.
- **Wazuh**: osquery results forwarded as logs.
- **Panel**: Shield → Processes / Network.
- **Test**: `osqueryi "select * from processes limit 1;"`.
- **Limit**: no kernel visibility beyond what the OS exposes.

### 2.8 CrowdSec

- **Install**: `pkg install crowdsec`; `config/crowdsec/`.
- **Jail**: `crowdsec` jail, outbound only.
- **pf**: bouncer writes to the `<crowdsec_banned>` table.
- **Wazuh**: `/var/log/crowdsec/crowdsec.log` localfile.
- **Panel**: Shield → Threats / Network.
- **Test**: `cscli decisions list`; a manual ban appears in `pfctl -t
  crowdsec_banned -T show`.
- **Limit**: community reputation can be wrong. Never ban admin nets; use the
  whitelist profile.

### 2.9 fail2ban

- **Install**: `pkg install py311-fail2ban`; `config/fail2ban/jail.local`.
- **Jail**: host-level (needs pf control).
- **pf**: progressive bans to pf tables.
- **Wazuh**: `/var/log/fail2ban.log` localfile.
- **Panel**: Shield → Firewall / Threats.
- **Test**: 5 bad SSH logins → IP banned; `pfctl -t fail2ban -T show`.
- **Limit**: does not stop distributed low-rate attacks. CrowdSec + pf rate
  limits help.

### 2.10 Suricata

- **Install**: `pkg install suricata`; `config/suricata/`.
- **Jail**: `suricata` jail with vnet; IPS needs host NIC access.
- **pf**: mirror/divert traffic to the jail; no public port.
- **Wazuh**: `/var/log/suricata/eve.json` localfile (JSON).
- **Panel**: Shield → Network.
- **Test**: `suricata -T -c ...`; a test rule fires; eve.json shows it.
- **Limit**: IDS/IPS only sees traffic it can see. Encrypted traffic needs
  metadata rules. Desktop is IDS-only.

### 2.11 Crypto: LibreSSL + libsodium + Ring

- **Install**: base LibreSSL, `pkg install libsodium`; Rust crates for Ring.
- **Jail**: crypto is a library, not a daemon.
- **pf**: TLS 1.3 only on exposed services; 1.2 disabled where possible.
- **Wazuh**: crypto errors are logged; no plaintext secrets.
- **Panel**: Shield → Encryption.
- **Test**: `openssl s_client -tls1_3`; constant-time checks in aegis-crypt;
  no TLS 1.0/1.1 accepted.
- **Limit**: FIPS mode is not certified. Constant-time code reduces, not
  eliminates, side channels. Hardware attacks need hardware countermeasures.

### 2.12 FIDO2 / libfido2

- **Install**: `pkg install libfido2 pam_u2f`; PAM drop-in.
- **Jail**: auth happens at the host login boundary.
- **pf**: none.
- **Wazuh**: auth success/failure logged.
- **Panel**: Shield → Dashboard / Audited Root.
- **Test**: `sudo -v` with the key; without the key it fails; recovery works.
- **Limit**: a compromised host can proxy the key prompt. Use a hardware key
  with user presence and a PIN.

### 2.13 Sigstore / cosign

- **Install**: `pkg install cosign` or Go install in CI.
- **Jail**: CI only.
- **pf**: none.
- **Wazuh**: signature verification failure is a critical alert.
- **Panel**: Shield → Code Integrity / Updates.
- **Test**: tamper a package; the update refuses and alerts.
- **Limit**: signing proves origin, not absence of bugs. Reproducible builds
  and human review still matter.

### 2.14 cargo-audit / cargo-vet / cargo-deny / Trivy / Syft

- **Install**: `cargo install cargo-audit cargo-vet cargo-deny`; `pkg install
  trivy syft`.
- **Jail**: CI.
- **pf**: none.
- **Wazuh**: CI report is attached to the release; failures block the build.
- **Panel**: Shield → Code Integrity.
- **Test**: a known-vulnerable dependency fails the gate; SBOM lists every
  crate and package.
- **Limit**: advisory databases lag. A clean audit is not proof of safety.

### 2.15 AFL++ / cargo-fuzz

- **Install**: `pkg install afl++`; `cargo install cargo-fuzz`.
- **Jail**: CI sandbox.
- **pf**: no network in the fuzzer sandbox.
- **Wazuh**: a crash is a release blocker, not a runtime alert.
- **Panel**: Shield → Code Integrity.
- **Test**: 1e9 execs on every parser, 0 crashes, before phase sign-off. The
  gate is recorded in `docs/TEST_MATRIX.md`.
- **Limit**: fuzzing finds crashes, not logic flaws. Human review and red-team
  are still required.

---

## 3. Per-profile wiring

`scripts/aegis-profile-setup.sh <profile>` applies the whole bundle:

1. Installs packages from `config/aegis-packages-<profile>.txt`.
2. Copies the profile pf ruleset and helper tables.
3. Copies jail templates and applies rctl caps.
4. Copies Wazuh, CrowdSec, fail2ban, Suricata, YARA, ClamAV, AIDE, osquery
   configs.
5. Configures TPM (or Pi OTP) and OpenBSM audit.
6. Enables services for the profile.
7. For server/enterprise, installs the Cloudflare Tunnel jail.

Run `sh scripts/aegis-profile-setup.sh --check <profile>` on any host to
verify that every required config exists.

---

## 4. Shield panels

Each tool maps to a panel. The preview shows static data; the real build reads
live state.

| Panel | Data source |
|---|---|
| Firewall | `pfctl -s info`, `pfctl -sr` |
| Threats | YARA/ClamAV alerts, quarantine |
| Integrity | AIDE report, veriexec |
| Network | osquery sockets, Suricata eve.json |
| Dashboard | Wazuh agent status, aegis-core score |
| Incident Log | `/var/log/aegis/incidents.jsonl` |
| Attest | TPM PCR / Pi OTP result |
| Code Integrity | CI gates, SBOM, signatures |
| Profiles | `/etc/aegis/profile.conf` |
| Compatibility | `docs/COMPAT_MATRIX.md` status |
| Cloudflare | cloudflared status |
| Team | Keycloak roles, tenants |
| MDM | enrolled devices |
| Behavioral | `aegis-behavior` alerts |
| Security Tools | this stack |

---

## 5. What is skipped (and why)

| Skipped | Why |
|---|---|
| Falco / Tracee | Linux eBPF only. Replaced by dtrace + OpenBSM + MACF. |
| Docker / Podman | No Linux kernel. Use bhyve + jails. |
| Flatpak / Snap | No Linux kernel namespaces/systemd. Use pkg. |
| Multiple firewalls (pf + ipfw + nftables) | Conflict. pf only. |
| Multiple AV engines | Redundant. ClamAV + YARA only. |
| Elastic on desktop | Too heavy. Wazuh agent only. |
| Duplicate SIEMs | Wazuh only. |
| Cloud-only scanners | Break air-gap. Optional only. |

---

## 6. Test checklist

| Tool | Test | Evidence |
|---|---|---|
| pf | default deny, rate limit | `pfctl -s info`, nmap |
| jails | isolation | `jls`, cross-jail read fails |
| TPM | PCR compare | `aegis-core attest-check` |
| YARA/ClamAV | sample detect | scanner log |
| AIDE | change detect | AIDE report |
| Wazuh | agent active, alert | manager dashboard |
| osquery | query returns | query output |
| CrowdSec | ban in pf table | `cscli`, `pfctl -t` |
| fail2ban | ban after 5 fails | `pfctl -t fail2ban` |
| Suricata | test rule fires | eve.json |
| Crypto | TLS 1.3 only | `openssl s_client` |
| FIDO2 | key required | `sudo -v` |
| cosign | tamper refused | update log |
| CI scans | vulnerable dep blocked | CI run |
| fuzzing | 0 crashes | CI artifact |

These tests require a FreeBSD host and, for some, hardware. In this Linux
sandbox only the config checks and the Rust unit tests run. See
`docs/TEST_MATRIX.md` for the honest status.
