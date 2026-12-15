# AEGIS-OS Security Tool Stack

Integrated by role. Skipped items are listed to avoid bloat and conflicts.

## Core security

| Tool | Role | Server | Desktop |
|---|---|---|---|
| YARA-X | Malware signatures | yes | yes |
| ClamAV | Antivirus engine | yes | yes |
| rkhunter | Rootkit detection | yes | yes |
| chkrootkit | Rootkit detection | yes | yes |
| AIDE | File integrity | yes | yes |
| Wazuh (agent + manager) | HIDS + SIEM + EDR | yes | yes |
| osquery | Endpoint visibility | yes | yes |
| Lynis | Hardening audit | yes | yes |
| Volatility 3 | Memory forensics (incident response only) | yes | limited |

## Network

| Tool | Role | Server | Desktop |
|---|---|---|---|
| Suricata | IDS/IPS | yes | optional |
| Zeek | Network monitor | yes | limited |
| CrowdSec | Collaborative auto-ban | yes | yes |
| fail2ban | Auto-ban | yes | yes |
| ntopng | Traffic monitoring | yes | limited |
| tshark | Packet analysis | yes | yes |
| Unbound | DNS-over-HTTPS/TLS | yes | yes |
| Nmap | Defensive scanning | yes | yes |
| Nuclei | Vuln scanner | yes | yes |
| OpenVAS/Greenbone | Vuln scanner | server only | no |

## Crypto

| Tool | Role | Server | Desktop |
|---|---|---|---|
| LibreSSL / OpenSSL | TLS/crypto | yes | yes |
| libsodium | Modern crypto | yes | yes |
| Ring (Rust) | Crypto lib | yes | yes |
| RustCrypto | Rust crypto | yes | yes |
| age | File encryption | yes | yes |
| GnuPG | PGP signing | yes | yes |
| HashiCorp Vault | Secrets management | server essential | limited |
| SOPS | Secrets encryption | yes | yes |
| Sigstore / cosign | Artifact signing | yes | yes |

## Auth

| Tool | Role | Server | Desktop |
|---|---|---|---|
| PAM | Auth (native) | yes | yes |
| FIDO2 / libfido2 | Hardware key auth | yes | yes |
| YubiKey tools | Hardware key mgmt | yes | yes |
| Authelia | 2FA/reverse proxy auth | server web apps | limited |
| Keycloak | Identity/SSO | server enterprise | limited |
| OpenLDAP | Directory | server enterprise | limited |
| FreeIPA | Identity mgmt | server enterprise | limited |

## SIEM / logging

| Tool | Role | Server | Desktop |
|---|---|---|---|
| Wazuh | SIEM + HIDS | yes | agent only |
| rsyslog | System logging | yes | yes |
| Fluent Bit | Log forwarding | yes | yes |
| osquery | Endpoint queries | yes | yes |
| Elastic Security | Optional SIEM | server only | no |
| Graylog | Optional SIEM | server only | no |

## Supply chain / code integrity

| Tool | Role | Server | Desktop |
|---|---|---|---|
| cargo-audit | Rust vuln scan | yes | yes |
| cargo-vet | Rust review | yes | yes |
| cargo-deny | Rust license/vuln | yes | yes |
| Trivy | Vuln scan | yes | yes |
| Grype | SBOM vuln | yes | yes |
| Syft | SBOM gen | yes | yes |
| CodeQL | Static analysis | yes (CI) | yes (CI) |
| Semgrep | Static analysis | yes (CI) | yes (CI) |
| AFL++ | Fuzzing | yes (CI) | yes (CI) |
| cargo-fuzz | Rust fuzzing | yes (CI) | yes (CI) |
| Miri | Rust UB check | yes (CI) | yes (CI) |
| KLEE | Symbolic exec | CI, crypto paths | CI, crypto paths |

## Server-side services

| Tool | Role | Server | Desktop |
|---|---|---|---|
| nginx or Caddy | Web server | yes | no |
| HAProxy | Load balancer | yes | no |
| ModSecurity + OWASP CRS / Coraza | WAF | yes | no |
| PostgreSQL | Database | yes (in jail) | no |
| Redis | Cache | yes (in jail) | no |
| Let's Encrypt (certbot/acme.sh) | TLS certs | yes | no |
| Cloudflare (free tier) | DDoS protection | external, free | no |

## Threat intel / anti-AI

| Tool | Role | Server | Desktop |
|---|---|---|---|
| MISP | Threat intel platform | server | limited |
| OpenCTI | Threat intel | server | limited |
| CrowdSec | Community IP intel | yes | yes |
| AbuseIPDB / Spamhaus feeds | IP reputation | yes | yes |
| MITRE ATT&CK mapping | Framework | yes | yes |
| CISA KEV feed | Known exploited vulns | yes | yes |
| pf rate limits | Connection limiting | yes | yes |
| GeoIP blocking (pf + MaxMind) | Country blocking | yes | yes (server especially) |
| Honeypots (custom) | Trap AI scanners | server | limited |
| Tarpitting (pf) | Slow attackers | yes | yes |
| Proof-of-work challenges (custom) | Expensive for AI | web only | limited |
| Anomaly ML (custom, scikit-learn/ONNX) | On-device ML | yes | yes |
| Suricata ML rules | ML-enhanced IDS | server | limited |
| Zeek ML scripts | ML network analysis | server | limited |

## Skipped (to avoid bloat / conflict)

| Tool | Why skip |
|---|---|
| Multiple firewalls (pf + ipfw + nftables) | Conflicts — pick pf only |
| Multiple AV engines (ClamAV + 3 others) | Redundant — pick ClamAV + YARA |
| Elastic on desktop | Too heavy — use Wazuh agent only |
| Falco/Tracee on FreeBSD | Linux-only — use dtrace + OpenBSM instead |
| Cloud-dependent tools (VirusTotal-only, etc.) | Breaks air-gap — use as optional |
| Abandoned projects (old OSSEC, old Snort 2) | Use maintained forks (Wazuh, Snort 3) |
| Root-everywhere tools | Breaks least privilege — jail them |
| Duplicate SIEMs (Wazuh + Elastic + Graylog) | Pick one — Wazuh is best |

## v5 profile bundles

One core, four profiles. See docs/INTEGRATION.md for install, jail, pf,
Wazuh, Shield panel, and test for each tool.

| Tool | Pi | Desktop | Server | Enterprise |
|---|---|---|---|---|
| pf | yes | yes | yes | yes |
| Capsicum + jails + rctl | yes | yes | yes | yes |
| TPM2 / Pi OTP | OTP | TPM | TPM | TPM |
| YARA-X + ClamAV | yes | yes | yes | yes |
| AIDE | yes | yes | yes | yes |
| Wazuh | agent | agent | agent + manager | agent + manager |
| osquery | yes | yes | yes | yes |
| CrowdSec | yes | yes | yes | yes |
| fail2ban | yes | yes | yes | yes |
| Suricata | — | IDS | IDS/IPS | IDS/IPS |
| LibreSSL + libsodium + Ring | yes | yes | yes | yes |
| FIDO2 | opt | yes | yes | yes |
| Sigstore / cosign | CI | CI | yes | yes |
| cargo-audit / vet / Trivy / Syft | CI | CI | CI | CI |
| AFL++ / cargo-fuzz | CI | CI | CI | CI |
| aegis-behavior (dtrace + OpenBSM) | yes | yes | yes | yes |
| cloudflared | — | — | yes | yes |
| Keycloak | — | — | — | yes |
| Vault | — | — | — | yes |
| Ansible / Terraform | — | — | — | yes |
