terraform {
  required_version = ">= 1.9"

  # Minimum versions only. The root module that calls this one pins them.
  # See docs/adr/0019.
  required_providers {
    # Plain azurerm on purpose, to keep the first layer's dependencies small.
    # The caller sets `storage_use_azuread = true`, because the state storage
    # account disables shared keys. See README.md.
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6"
    }
  }
}
