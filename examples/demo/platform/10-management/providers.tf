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

  # State lives in the bootstrap storage account, one blob per layer
  # (docs/adr/0006, docs/adr/0024). examples/demo/backend.hcl supplies the
  # account, so init with: terraform init "-backend-config=../../backend.hcl"
  backend "azurerm" {
    key = "platform/10-management.tfstate"
    # Microsoft Entra ID only: the account has no shared keys.
    use_azuread_auth = true
  }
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
