# Example: AEGIS Enterprise cluster + one tenant + Cloudflare Tunnel
terraform {
  required_providers {
    aegis = {
      source  = "piexed/aegis"
      version = "0.1.0"
    }
  }
}

provider "aegis" {
  endpoint = "https://shield.aegis.example"
  # token comes from AEGIS_TOKEN (injected from Vault; never in files)
  profile  = "enterprise"
}

resource "aegis_node" "ent_01" {
  hostname = "ent-01"
  profile  = "enterprise"
  address  = "10.10.0.11"
  role     = "control"
  tags = {
    cluster = "prod"
    region  = "eu"
  }
}

resource "aegis_node" "ent_02" {
  hostname = "ent-02"
  profile  = "enterprise"
  address  = "10.10.0.12"
  role     = "worker"
}

resource "aegis_tenant" "acme" {
  name         = "acme"
  dataset      = "zroot/aegis/tenants/acme"
  memory_limit = "4G"
  admin_emails = ["admin@acme.example"]
  audit_worm   = true
}

resource "aegis_cloudflare_tunnel" "shield" {
  name         = "aegis-shield"
  hostname     = "shield.aegis.example"
  origin       = "http://127.0.0.1:8443"
  access_policy = "aegis-security-officers"
  vault_path   = "kv/aegis/cloudflare/tunnel-token"
}
