# terraform-provider-aegis (skeleton)

Terraform provider for provisioning AEGIS-OS nodes, tenants, and Cloudflare
tunnels as code.

- Resources: `aegis_node`, `aegis_tenant`, `aegis_cloudflare_tunnel`
- Provider auth: `AEGIS_TOKEN` from Vault, `AEGIS_ENDPOINT` for the Shield API
- Status: **skeleton** — schema, validation, and provider wiring compile
  against Terraform Plugin SDK v2. The API calls land in Phase 2 of v5.
- Build: `go build ./...`
- Example: `examples/main.tf`

Tokens are never stored in Terraform state. The tunnel token stays in Vault
(`kv/aegis/cloudflare/tunnel-token`) and is injected into the jail at runtime.
