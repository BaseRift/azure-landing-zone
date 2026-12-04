terraform {
  required_version = ">= 1.9"

  # Minimum versions only. The root module that calls this one pins them.
  # See docs/adr/0019.
  required_providers {
    # The workspace module needs azurerm 4.36 or later.
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.36"
    }
    # locals.tf builds the workspace ID with an azapi provider function.
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.12"
    }
  }
}
