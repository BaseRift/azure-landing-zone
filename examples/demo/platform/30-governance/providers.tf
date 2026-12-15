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

  # State lives in the bootstrap storage account, one blob per layer
  # (docs/adr/0006, docs/adr/0024). examples/demo/backend.hcl supplies the
  # account, so init with: terraform init "-backend-config=../../backend.hcl"
  backend "azurerm" {
    key = "platform/30-governance.tfstate"
    # Microsoft Entra ID only: the account has no shared keys.
    use_azuread_auth = true
  }
}

provider "alz" {
  library_references = [
    {
      # Keep this in step with the release that docs/policies.md names.
      path = "platform/alz"
      ref  = "2026.11.0"
    },
    {
      # The BaseRift hierarchy and trimmed archetypes, which ship with the
      # governance module. A deployment in another repository points at the
      # same folder with a git URL and the module's ref. See docs/adr/0003
      # and docs/adr/0019.
      custom_url = "${path.root}/../../../../modules/governance/lib"
    },
  ]
}

provider "azapi" {
  # Pin the tenant. This layer changes the tenant root group, so it must never
  # run against whichever tenant the Azure CLI happens to have selected.
  tenant_id       = var.tenant_id
  subscription_id = var.management_subscription_id
}
