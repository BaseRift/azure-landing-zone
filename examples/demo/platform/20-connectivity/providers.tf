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

  # State lives in the bootstrap storage account, one blob per layer
  # (docs/adr/0006, docs/adr/0024). examples/demo/backend.hcl supplies the
  # account, so init with: terraform init "-backend-config=../../backend.hcl"
  backend "azurerm" {
    key = "platform/20-connectivity.tfstate"
    # Microsoft Entra ID only: the account has no shared keys.
    use_azuread_auth = true
  }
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
