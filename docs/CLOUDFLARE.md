# Cloudflare Integration

Version 9.1.0 · v5 · Built and engineered by Piexed Inc Core Engineer.

AEGIS-OS integrates Cloudflare at the edge: Tunnel, Access, WAF, DNS, WARP,
R2, and optional Workers. Tokens live in Vault, never in files or Git.

Honest limit: Cloudflare is an external service. It sees TLS-terminated
traffic at its edge unless you use a full (strict) tunnel to your origin.
Cloudflare protects against L3/L4 DDoS; AEGIS handles L7 policy. Cloudflare is
not required for the OS to work.

---

## 1. What each feature does

| Feature | How AEGIS uses it |
|---|---|
| Tunnel (`cloudflared`) | expose Shield UI and web apps with **no open inbound port** |
| Access (Zero Trust) | SSO + device posture in front of the Shield UI |
| WAF | managed rules in front of public apps; Coraza is the local fallback |
| DNS | Unbound forwards DoH to Cloudflare (`1.1.1.1`) |
| WARP | optional outbound privacy tunnel; no inbound exposure |
| R2 | encrypted off-site audit/backup target (client-side encrypted) |
| Workers | optional edge rate limiting for public apps |
| DDoS | L3/L4 absorbed at the edge; AEGIS pf handles L7 limits |

---

## 2. Setup (Server / Enterprise)

### 2.1 Prerequisites

- A domain on Cloudflare (nameservers point to Cloudflare).
- A Cloudflare API token with `Account: Cloudflare Tunnel:Edit`,
  `Zone: DNS:Edit`, and `Account: Access: Apps and Policies:Edit`.
- Vault running (`vault server -config ...`), unsealed.
- The `cloudflared` package.

### 2.2 Store the token in Vault (never in a file or shell history)

```sh
# Run interactively. Do not paste the token into a script.
vault kv put kv/aegis/cloudflare/api-token token=-
vault kv put kv/aegis/cloudflare/tunnel-token token=-
vault policy write aegis-edge /usr/local/share/aegis/aegis-policy.hcl
```

The tunnel token is created with:

```sh
cloudflared tunnel create aegis-shield
# The command prints the token; store it in Vault, not in a file.
```

### 2.3 Install the jail and config

```sh
sh scripts/cloudflare-setup.sh
```

This copies `config/cloudflare/cloudflared/config.yml` and
`config/cloudflare/jail.conf`, fetches the token from Vault at install time,
and starts the `cloudflared` jail. The jail is outbound-only.

### 2.4 DNS routes

```sh
cloudflared tunnel route dns aegis-shield shield.aegis.example
cloudflared tunnel route dns aegis-shield app.aegis.example
cloudflared tunnel route dns aegis-shield wazuh.aegis.example
```

Keep the origin hostnames in `config/cloudflare/cloudflared/config.yml`.

### 2.5 Cloudflare Access (Zero Trust)

Create an Access application for `shield.aegis.example`:

- Policy 1: `security-officer` group, allow.
- Policy 2: `operator` group, allow with device posture.
- Everything else: block.

Access sends identity headers to the origin. The Shield UI validates the
`Cf-Access-Jwt-Assertion` header against the team's public keys. Do not trust
the header without verification.

### 2.6 WAF and rate limiting

- Enable the Cloudflare managed WAF ruleset for public app hostnames.
- Add a rate limit: 60 requests/minute per IP for public apps.
- Local fallback: Coraza + OWASP CRS in the web jail, in case Cloudflare is
  bypassed.

### 2.7 WARP (optional)

```sh
# On the client, not the server. Route only selected traffic.
warp-cli connect
```

WARP is a privacy and egress control, not a security boundary. It does not
replace WireGuard for site-to-site links.

### 2.8 R2 backups (encrypted)

```sh
# Client-side encryption first. Never upload plaintext.
age -r "$AEGIS_AGE_RECIPIENT" -o audit.tar.gz.age audit.tar.gz
rclone copyto audit.tar.gz.age r2:aegis-backups/audit.tar.gz.age
```

Set `AEGIS_WORM_TARGET` and `AEGIS_AGE_RECIPIENT` for
`scripts/audit-export.sh`. Use an R2 bucket with object lock for WORM.

### 2.9 Workers (optional)

Deploy a Worker that rate-limits by IP before requests reach the tunnel.
Keep the Worker source in `config/cloudflare/worker.js` and review it like
any other code.

---

## 3. pf and jail model

- `cloudflared` runs in its own jail with an epair and its own IP.
- The host opens **no** inbound port for the tunnel.
- The pf ruleset for server/enterprise does not allow direct 80/443 from the
  internet.
- `cloudflared` can reach only the local origins on the jail vnet.
- rctl caps memory at 256 MB for the tunnel jail.

---

## 4. Shield panel

AEGIS Shield → **Cloudflare** shows:

- Tunnel status (up/down), connector ID, last handshake.
- Edge hostnames and Access policy.
- WAF mode (managed/local fallback).
- Token source (Vault path), last rotation.
- Blocked requests (last hour), DDoS events.

The panel reads `/var/log/aegis/cloudflare.status` and
`/var/log/cloudflared/cloudflared.log`. The preview shows a static version.

---

## 5. Rotation

1. Create a new API token in Cloudflare.
2. `vault kv put kv/aegis/cloudflare/api-token token=-`
3. Reload `cloudflared` and the Shield integration.
4. Revoke the old token in Cloudflare.
5. Record the rotation in the audit log: `aegis-core log "cf token rotated"`.

Rotate every 90 days, and immediately on suspicion.

---

## 6. Test checklist

| Test | Pass criteria |
|---|---|
| Tunnel up | `jls \| grep cloudflared`; log says `Registered tunnel connection` |
| No open port | external `nmap` sees no 80/443 on the origin |
| Access enforced | unauthenticated request to Shield is blocked at the edge |
| WAF | a test SQLi request is blocked |
| Rate limit | 61st request in a minute is 429 |
| Token | not present in any file under Git; Vault path readable only by policy |
| R2 | uploaded archive is encrypted and object-locked |

Not run in this repo (needs a real Cloudflare account and FreeBSD host).
