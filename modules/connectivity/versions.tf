terraform {
  # avm-res-network-networksecuritygroup needs Terraform 1.11 or later.
  required_version = ">= 1.11"

  # Minimum versions only. The root module that calls this one pins them.
  # See docs/adr/0019.
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.36"
    }
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.12"
    }
  }
}
