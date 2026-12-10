terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # No backend block: bootstrap always keeps local state, because it creates
  # the storage that the other layers' state lives in. See docs/adr/0002.
}

provider "azurerm" {
  features {}

  tenant_id       = var.tenant_id
  subscription_id = var.subscription_id

  # The state storage account disables shared keys, so the provider must use
  # Microsoft Entra ID for data-plane calls such as creating the container.
  storage_use_azuread = true
}
