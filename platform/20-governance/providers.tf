terraform {
  required_version = ">= 1.9"

  required_providers {
    # The alz provider reads the ALZ library and works out the policy
    # assignments for each management group. avm-ptn-alz needs it.
    alz = {
      source  = "Azure/alz"
      version = "~> 0.22.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
  }

  # No backend block yet: state is local until the state migration.
  # See docs/adr/0002.
}

provider "alz" {
  library_references = [
    {
      # Keep this in step with the release that docs/policies.md names.
      path = "platform/alz"
      ref  = "2026.11.0"
    },
    {
      # The ALZ-lite hierarchy and trimmed archetypes. See docs/adr/0003.
      custom_url = "${path.root}/lib"
    },
  ]
}

provider "azapi" {
  # Pin the tenant. This layer changes the tenant root group, so it must never
  # run against whichever tenant the Azure CLI happens to have selected.
  tenant_id       = var.tenant_id
  subscription_id = var.management_subscription_id
}
