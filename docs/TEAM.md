# Team, SSO, RBAC, and Multi-Tenancy (Enterprise)

Version 9.1.0 · v5 · Built and engineered by Piexed Inc Core Engineer.

AEGIS-Enterprise is team-ready: SSO, three roles, per-tenant isolation,
central Wazuh, hash-chained audit export, Ansible/Terraform, and GitOps.

---

## 1. Roles (RBAC)

| Role | Can | Cannot |
|---|---|---|
| `user` | use apps, see own data, see privileged-action feed | change policy, approve overrides |
| `operator` | deploy services, run updates, view all tenant dashboards | change security policy, approve break-glass |
| `security-officer` | approve sensitive actions, approve break-glass, change policy | silently bypass audit (all actions logged) |

Separation of duties: one person cannot hold `operator` and
`security-officer` at the same time for the same tenant. Break-glass needs
2 approvers, or 1 approver + FIDO2, plus a written reason of 20+ characters.
Everything is written to the WORM audit log.

---

## 2. SSO with Keycloak

```sh
# In the keycloak jail:
/opt/keycloak/bin/kc.sh import --file /opt/keycloak/conf/aegis-realm.json
```

The realm file is `config/keycloak/aegis-realm.json`:

- Realm `aegis`, TLS required externally.
- Roles: `user`, `operator`, `security-officer`.
- Clients: `aegis-shield` (confidential, OIDC + PKCE) and `aegis-cli`
  (public, device flow).
- Brute-force protection on.
- Optional FreeIPA/LDAP identity provider (disabled by default; fill the bind
  password from Vault).

### FreeIPA / LDAP

1. Create a bind account in FreeIPA with read-only rights.
2. Store its password in Vault: `kv/aegis/keycloak/ldap-bind`.
3. Enable the `freeipa-ldap` provider in the realm and set the bind password
   from Vault at startup.
4. Map LDAP groups to realm roles (`operator`, `security-officer`).

### WebAuthn / Passkeys

Enable the WebAuthn required action for all users. Hardware keys are the
second factor for break-glass and for the Shield UI.

---

## 3. Multi-tenancy

Each tenant gets:

- its own encrypted ZFS dataset `zroot/aegis/tenants/<tenant>`,
- its own jail with its own vnet and IP (`config/jails/tenant-jail.template`),
- its own hash-chained audit log `/var/log/aegis/tenants/<tenant>.jsonl`,
- its own Wazuh agent group `tenant-<tenant>` and dashboard,
- its own Keycloak group.

No cross-tenant visibility: separate mounts, separate jails, separate logs.
Administrators access tenant data only through audited break-glass.

Create a tenant:

```sh
sh scripts/tenant-create.sh acme 10.77.2.10
```

Delete a tenant (requires security-officer approval):

```sh
# Snapshot first, then destroy the jail and dataset. Audit both steps.
zfs snapshot zroot/aegis/tenants/acme@removed-$(date -u +%Y%m%d)
jail -r acme
zfs destroy -r zroot/aegis/tenants/acme
aegis-core log "tenant acme removed by <user> approved by <officer>"
```

Never delete an audit log. Export it to WORM and keep it.

---

## 4. Ansible

`deploy/ansible/` contains the role collection:

| Role | Purpose |
|---|---|
| `aegis_base` | users, sysctls, audit, base packages |
| `aegis_deploy` | pf, jails, Wazuh, CrowdSec, Suricata, AIDE, osquery |
| `aegis_harden` | SSH, FIDO2, TPM, Capsicum, rctl, service removal |
| `aegis_update` | signed pkg repo, update timer, kernel auto-patch |
| `aegis_audit` | canaries, audit export, break-glass policy, Lynis |

```sh
cd deploy/ansible
ansible-playbook -i inventory.ini site.yml
ansible-playbook -i inventory.ini site.yml --limit enterprise
```

No plaintext secrets in inventory. Use `ansible-vault` or pull from Vault.
SSH is key-only; Ansible does not use passwords.

---

## 5. Terraform

`deploy/terraform/terraform-provider-aegis/` is a provider skeleton:

- `aegis_node` — profile, address, role, tags.
- `aegis_tenant` — dataset, memory limit, admins, WORM audit.
- `aegis_cloudflare_tunnel` — hostname, origin, Access policy, Vault path.

```sh
cd deploy/terraform/terraform-provider-aegis
go build ./...
cd examples && terraform init && terraform plan
```

State never contains tokens. `AEGIS_TOKEN` comes from Vault. The provider
validates input and wires the SDK; API calls are Phase 2.

---

## 6. GitOps

- Config lives in Git: pf rules, jail templates, Ansible, Terraform, policies.
- CI is self-hosted Forgejo/Gitea Actions. No third-party CI gets secrets.
- Every change goes through a pull request with one human reviewer.
- Signed commits only. Branch protection on `main`.
- Deploy is a pipeline: `verify` → `plan` → `apply` (security-officer
  approval for production).
- The audit log records the commit SHA for every deploy.

---

## 7. Secrets

- Vault is the source of truth. Paths: `kv/aegis/*`.
- SOPS for config that must live in Git (encrypted, key from Vault/KMS).
- Per-tenant namespaces: one Vault policy per tenant, no cross-read.
- No secret in a file, a command line, an image, or Terraform state.
- Rotate on a 90-day timer; rotate immediately on suspicion.

---

## 8. Audit and WORM

- Every privileged action is written to the hash-chained log.
- `aegis-core verify-log` checks the chain.
- `scripts/audit-export.sh` verifies the chain, encrypts with `age`, and copies
  to an object-locked R2/S3 bucket.
- SIEM: Wazuh manager aggregates all nodes and tenants.
- Break-glass entries are permanent and are never deleted.

---

## 9. Test matrix (team features)

| Test | Pass criteria |
|---|---|
| SSO | login through Keycloak for all three roles |
| RBAC | operator cannot approve break-glass |
| Separation of duties | one actor cannot hold both roles |
| Tenant isolation | tenant A cannot read tenant B dataset/jail/log |
| Central Wazuh | all nodes and tenants report |
| Audit export | chain verifies, archive is encrypted and object-locked |
| Ansible | clean hosts reach the hardened state |
| Terraform | plan/apply for a test tenant |
| GitOps | unsigned commit is rejected by branch protection |

Not run in this repo except config validation. Run on real nodes and record
evidence in `docs/TEST_MATRIX.md`.
