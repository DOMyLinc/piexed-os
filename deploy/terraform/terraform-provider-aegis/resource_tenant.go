package main

import (
	"context"
	"fmt"

	"github.com/hashicorp/terraform-plugin-sdk/v2/diag"
	"github.com/hashicorp/terraform-plugin-sdk/v2/helper/schema"
)

// resourceAegisTenant manages an isolated tenant: jail + ZFS dataset + audit.
func resourceAegisTenant() *schema.Resource {
	return &schema.Resource{
		CreateContext: resourceTenantCreate,
		ReadContext:   resourceTenantRead,
		DeleteContext: resourceTenantDelete,
		Schema: map[string]*schema.Schema{
			"name": {
				Type:        schema.TypeString,
				Required:    true,
				ForceNew:    true,
				Description: "Tenant name (lowercase, no spaces).",
			},
			"dataset": {
				Type:        schema.TypeString,
				Required:    true,
				Description: "ZFS dataset for the tenant (encrypted).",
			},
			"memory_limit": {
				Type:        schema.TypeString,
				Optional:    true,
				Default:     "2G",
				Description: "rctl memoryuse deny limit for the tenant jail.",
			},
			"admin_emails": {
				Type:        schema.TypeList,
				Optional:    true,
				Elem:        &schema.Schema{Type: schema.TypeString},
				Description: "Tenant admin accounts (Keycloak realm roles).",
			},
			"audit_worm": {
				Type:        schema.TypeBool,
				Optional:    true,
				Default:     true,
				Description: "Export the tenant hash-chained audit log to WORM storage.",
			},
			"audit_log": {
				Type:        schema.TypeString,
				Computed:    true,
				Description: "Computed audit log path.",
			},
		},
	}
}

func resourceTenantCreate(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	c, ok := m.(*aegisClient)
	if !ok {
		return diag.Errorf("provider not configured")
	}
	if c.Token == "" {
		return diag.Errorf("AEGIS_TOKEN is required to create a tenant")
	}
	name := d.Get("name").(string)
	d.SetId(name)
	_ = d.Set("audit_log", fmt.Sprintf("/var/log/aegis/tenants/%s.jsonl", name))
	return nil
}

func resourceTenantRead(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	return nil
}

func resourceTenantDelete(ctx context.Context, d *schema.ResourceData, m interface{}) diag.Diagnostics {
	d.SetId("")
	return nil
}
