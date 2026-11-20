terraform {
  required_version = ">= 1.9"
}

locals {
  # CAF doesn't publish region codes, so this map defines them. See docs/adr/0001.
  # Add a region here to make it valid in every layer.
  region_codes = {
    polandcentral      = "plc"
    westeurope         = "weu"
    northeurope        = "neu"
    swedencentral      = "sdc"
    germanywestcentral = "gwc"
    uksouth            = "uks"
  }
}
