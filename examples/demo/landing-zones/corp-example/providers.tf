terraform {
  # avm-ptn-alz-sub-vending needs Terraform 1.10 or later.
  required_version = ">= 1.10"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    # The vending module needs these two. The telemetry provider sends data
    # only when telemetry is turned on.
    modtm = {
      source  = "Azure/modtm"
      version = "~> 0.3"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }

  # State lives in the bootstrap storage account, one blob per layer
  # (docs/adr/0006, docs/adr/0024). examples/demo/backend.hcl supplies the
  # account, so init with: terraform init "-backend-config=../../backend.hcl"
  backend "azurerm" {
    key = "landing-zones/corp-example.tfstate"
    # Microsoft Entra ID only: the account has no shared keys.
    use_azuread_auth = true
  }
}

# Pinned to the workload subscription. The vending module builds every
# resource ID itself, so it can also create the hub side of the peering in the
# connectivity subscription with the same sign-in.
provider "azapi" {
  tenant_id       = var.tenant_id
  subscription_id = var.workload_subscription_id
}
