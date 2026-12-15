# AEGIS-OS — Vault policy for edge + tool secrets (no plaintext tokens)
# Write: vault policy write aegis-edge config/vault/aegis-policy.hcl
# Secrets live under kv/aegis/*. Rotate with: vault kv put ... (then reload).
# Cloudflare API token is stored here, never in files or Git.

path "kv/data/aegis/cloudflare/*" {
  capabilities = ["read"]
}

path "kv/data/aegis/crowdsec/*" {
  capabilities = ["read"]
}

path "kv/data/aegis/tenant/*" {
  capabilities = ["read", "create", "update"]
}

path "kv/metadata/aegis/*" {
  capabilities = ["list", "read"]
}

# Break-glass approvals: security-officer role only, 2FA enforced by Vault.
path "kv/data/aegis/breakglass/*" {
  capabilities = ["read", "create"]
}

# No delete capability on audit-related paths: WORM by policy.
path "sys/audit/*" {
  capabilities = ["read"]
}

# Auto-rotate Cloudflare API token (used by aegis-update timer).
path "sys/leases/revoke" {
  capabilities = ["update"]
}
