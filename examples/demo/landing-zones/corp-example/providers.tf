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

  # No backend block yet: state is local until the state migration.
  # See docs/adr/0002.
}

# Pinned to the workload subscription. The vending module builds every
# resource ID itself, so it can also create the hub side of the peering in the
# connectivity subscription with the same sign-in.
provider "azapi" {
  tenant_id       = var.tenant_id
  subscription_id = var.workload_subscription_id
}
