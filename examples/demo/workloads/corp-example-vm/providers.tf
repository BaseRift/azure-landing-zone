terraform {
  required_version = ">= 1.10"

  required_providers {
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

  # State lives in the bootstrap storage account, one blob per layer
  # (docs/adr/0006, docs/adr/0024). examples/demo/backend.hcl supplies the
  # account, so init with: terraform init "-backend-config=../../backend.hcl"
  backend "azurerm" {
    key = "workloads/corp-example-vm.tfstate"
    # Microsoft Entra ID only: the account has no shared keys.
    use_azuread_auth = true
  }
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
