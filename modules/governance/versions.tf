terraform {
  required_version = ">= 1.9"

  # Minimum versions only. The root module that calls this one pins them.
  # See docs/adr/0019.
  required_providers {
    # The caller configures this provider with two libraries: the ALZ library,
    # and this module's lib/ folder. See README.md.
    alz = {
      source  = "Azure/alz"
      version = ">= 0.22.1"
    }
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.12"
    }
  }
}
