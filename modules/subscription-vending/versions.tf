terraform {
  # avm-ptn-alz-sub-vending needs Terraform 1.10 or later. Validations that
  # read other variables need 1.9.
  required_version = ">= 1.10"

  # Minimum versions only. The root module that calls this one pins them.
  # See docs/adr/0019.
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = ">= 2.12"
    }
    # The vending module needs these two. Declared here so tests can mock
    # them. The telemetry provider sends data only when telemetry is on.
    modtm = {
      source  = "Azure/modtm"
      version = ">= 0.3"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}
