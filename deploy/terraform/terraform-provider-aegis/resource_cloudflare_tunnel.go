package main

import (
	"context"
	"fmt"

	"github.com/hashicorp/terraform-plugin-sdk/v2/diag"
	"github.com/hashicorp/terraform-plugin-sdk/v2/helper/schema"
)

// resourceAegisCloudflareTunnel documents the edge integration as code.
// The tunnel token lives in Vault; this resource never stores it in state.
func resourceAegisCloudflareTunnel() *schema.Resource {
	return &schema.Resource{
		CreateContext: resourceTunnelCreate,
		ReadContext:   resourceTunnelRead,
		DeleteContext: resourceTunnelDelete,
		Schema: map[string]*schema.Schema{
			"name": {
				Type:        schema.TypeString,
				Required:    true,
				ForceNew:    true,
				Description: "Tunnel name.",
			},
			"hostname": {
				Type:        schema.TypeString,
				Required:    true,
				Description: "Public hostname routed through Cloudflare.",
			},
			"origin": {
				Type:        schema.TypeString,
				Required:    true,
				Description: "Local origin service URL (loopback).",
			},
			"access_policy": {
				Type:        schema.TypeString,
				Optional:    true,
				Default:     "aegis-admins",
				Description: "Cloudflare Access policy protecting the hostname.",
			},
			"vault_path": {
				Type:        schema.TypeString,
				Optional:    true,
				Default:     "kv/aegis/cloudflare/tunnel-token",
				Description: "Vault path to the tunnel token.",
			},
			"status": {
				Type:        schema.TypeString,
				Computed:    true,
				Description: "Tunnel status reported by cloudflared.",
			},
		},
	}
}

func resourceTunnelCreate(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	c, ok := m.(*aegisClient)
	if !ok {
		return diag.Errorf("provider not configured")
	}
	if c.Token == "" {
		return diag.Errorf("AEGIS_TOKEN is required to create a tunnel")
	}
	d.SetId(fmt.Sprintf("%s|%s|%s", d.Get("name"), d.Get("hostname"), d.Get("origin")))
	_ = d.Set("status", "configured")
	return nil
}

func resourceTunnelRead(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	return nil
}

func resourceTunnelDelete(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	d.SetId("")
	return nil
}
