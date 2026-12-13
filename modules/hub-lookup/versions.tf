terraform {
  required_version = ">= 1.10"

  # Minimum version only. The root module that calls this one pins it.
  # See docs/adr/0019.
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.12"
    }
  }
}
