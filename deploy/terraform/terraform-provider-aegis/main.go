// AEGIS-OS Terraform provider skeleton.
// Provisions AEGIS nodes and tenants through the aegis-core control socket
// (SSH/Ansible under the hood). Skeleton: compiles against Terraform Plugin
// SDK v2. Full schema wiring lands in Phase 2 of v5.
package main

import (
	"log"

	"github.com/hashicorp/terraform-plugin-sdk/v2/plugin"
)

func main() {
	plugin.Serve(&plugin.ServeOpts{
		ProviderFunc: Provider,
	})
	log.Println("aegis provider: serve started")
}
