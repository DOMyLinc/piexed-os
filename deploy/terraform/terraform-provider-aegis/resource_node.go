package main

import (
	"context"
	"fmt"

	"github.com/hashicorp/terraform-plugin-sdk/v2/diag"
	"github.com/hashicorp/terraform-plugin-sdk/v2/helper/schema"
)

// resourceAegisNode manages one AEGIS node (VM, Pi, bare-metal server).
func resourceAegisNode() *schema.Resource {
	return &schema.Resource{
		CreateContext: resourceNodeCreate,
		ReadContext:   resourceNodeRead,
		UpdateContext: resourceNodeUpdate,
		DeleteContext: resourceNodeDelete,
		Schema: map[string]*schema.Schema{
			"hostname": {
				Type:        schema.TypeString,
				Required:    true,
				ForceNew:    true,
				Description: "Node hostname.",
			},
			"profile": {
				Type:        schema.TypeString,
				Required:    true,
				Description: "AEGIS profile: pi, desktop, server, enterprise.",
				ValidateFunc: func(v interface{}, k string) ([]string, []error) {
					s := v.(string)
					for _, p := range []string{"pi", "desktop", "server", "enterprise"} {
						if s == p {
							return nil, nil
						}
					}
					return nil, []error{fmt.Errorf("%s must be pi, desktop, server or enterprise", k)}
				},
			},
			"address": {
				Type:        schema.TypeString,
				Required:    true,
				Description: "IP address or DNS name of the node.",
			},
			"role": {
				Type:        schema.TypeString,
				Optional:    true,
				Default:     "worker",
				Description: "Cluster role: control, worker, wazuh-manager.",
			},
			"tags": {
				Type:        schema.TypeMap,
				Optional:    true,
				Elem:        &schema.Schema{Type: schema.TypeString},
				Description: "Labels for inventory and Ansible.",
			},
			"status": {
				Type:        schema.TypeString,
				Computed:    true,
				Description: "Last reported node status.",
			},
		},
	}
}

func resourceNodeCreate(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	c, ok := m.(*aegisClient)
	if !ok {
		return diag.Errorf("provider not configured")
	}
	hostname := d.Get("hostname").(string)
	// Phase 2: call c.Endpoint + /api/v1/nodes with c.Token, or trigger the
	// Ansible aegis_deploy role. Skeleton records the node ID deterministically.
	if c.Token == "" {
		return diag.Errorf("AEGIS_TOKEN is required to create a node")
	}
	d.SetId(fmt.Sprintf("%s:%s:%s", c.Profile, hostname, d.Get("address").(string)))
	_ = d.Set("status", "planned")
	return nil
}

func resourceNodeRead(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	return nil
}

func resourceNodeUpdate(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	return resourceNodeRead(ctx, d, m)
}

func resourceNodeDelete(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	d.SetId("")
	return nil
}
