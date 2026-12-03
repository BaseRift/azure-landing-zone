terraform {
  # avm-res-network-networksecuritygroup needs Terraform 1.11 or later.
  required_version = ">= 1.11"

  required_providers {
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
  features {}

  tenant_id       = var.tenant_id
  subscription_id = var.connectivity_subscription_id
}

provider "azapi" {
  tenant_id       = var.tenant_id
  subscription_id = var.connectivity_subscription_id
}
