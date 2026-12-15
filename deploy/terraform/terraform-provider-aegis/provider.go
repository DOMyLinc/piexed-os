package main

import (
	"context"

	"github.com/hashicorp/terraform-plugin-sdk/v2/diag"
	"github.com/hashicorp/terraform-plugin-sdk/v2/helper/schema"
)

// Provider returns the AEGIS Terraform provider schema.
func Provider() *schema.Provider {
	return &schema.Provider{
		Schema: map[string]*schema.Schema{
			"endpoint": {
				Type:        schema.TypeString,
				Optional:    true,
				DefaultFunc: schema.EnvDefaultFunc("AEGIS_ENDPOINT", "https://shield.aegis.example"),
				Description: "AEGIS control endpoint.",
			},
			"token": {
				Type:        schema.TypeString,
				Optional:    true,
				Sensitive:   true,
				DefaultFunc: schema.EnvDefaultFunc("AEGIS_TOKEN", ""),
				Description: "API token. Prefer AEGIS_TOKEN from Vault, never a file.",
			},
			"profile": {
				Type:        schema.TypeString,
				Optional:    true,
				Default:     "server",
				Description: "Default profile: pi, desktop, server, enterprise.",
			},
		},
		ResourcesMap: map[string]*schema.Resource{
			"aegis_node":   resourceAegisNode(),
			"aegis_tenant": resourceAegisTenant(),
			"aegis_cloudflare_tunnel": resourceAegisCloudflareTunnel(),
		},
		ConfigureContextFunc: configureProvider,
	}
}

type aegisClient struct {
	Endpoint string
	Token    string
	Profile  string
}

func configureProvider(ctx context.Context, d *schema.ResourceData) (interface{}, diag.Diagnostics) {
	c := &aegisClient{
		Endpoint: d.Get("endpoint").(string),
		Token:    d.Get("token").(string),
		Profile:  d.Get("profile").(string),
	}
	if c.Token == "" {
		return nil, diag.Diagnostics{{
			Severity: diag.Warning,
			Summary:  "No AEGIS token configured",
			Detail:   "Set AEGIS_TOKEN or provider token. Read-only planning still works.",
		}}
	}
	return c, nil
}
