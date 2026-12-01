terraform {
  required_version = ">= 1.10"

  required_providers {
    # avm-res-web-staticsite uses azurerm for the Static Web App.
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.36"
    }
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    # avm-res-compute-virtualmachine needs these. random generates the admin
    # password, and the module keeps it in state.
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6.2, < 4.0.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.13"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # No backend block yet: state is local until the state migration.
  # See docs/adr/0002.
}

provider "azurerm" {
  features {}
  tenant_id       = var.tenant_id
  subscription_id = var.workload_subscription_id
}

provider "azapi" {
  tenant_id       = var.tenant_id
  subscription_id = var.workload_subscription_id
}
