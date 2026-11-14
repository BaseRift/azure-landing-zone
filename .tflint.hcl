# TFLint configuration for every Terraform root module and module in this repo.
# Run from the repository root:
#   tflint --init        (once, downloads the plugins below)
#   tflint --recursive

config {
  # Also lint the local modules that root modules call.
  call_module_type = "local"
}

# Core Terraform rules: unused declarations, missing types, naming, and so on.
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# Azure-specific rules, for example, invalid VM sizes or SKUs that validate misses.
# Pinned to an exact version so results don't change underneath us.
plugin "azurerm" {
  enabled = true
  version = "0.33.0"
  source  = "github.com/terraform-linters/tflint-ruleset-azurerm"
}
