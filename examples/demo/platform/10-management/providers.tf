terraform {
  required_version = ">= 1.9"

  required_providers {
    # The workspace module needs azurerm 4.36 or later.
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.36"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
  }

  # No backend block yet: state is local until the state migration.
  # See docs/adr/0002.
}

# Pin both providers to one tenant and subscription, whatever the Azure CLI
# has selected.
provider "azurerm" {
  features {
    # Off by default, so a destroy by mistake leaves 14 days to recover the
    # workspace and its data. Turn on only for a planned replacement.
    log_analytics_workspace {
      permanently_delete_on_destroy = var.permanently_delete_workspace_on_destroy
    }
  }

  tenant_id       = var.tenant_id
  subscription_id = var.management_subscription_id
}

provider "azapi" {
  tenant_id       = var.tenant_id
  subscription_id = var.management_subscription_id
}
