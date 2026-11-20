variable "location" {
  description = "Azure region, for example, polandcentral."
  type        = string

  validation {
    condition     = contains(keys(local.region_codes), var.location)
    error_message = "location must be one of the regions in the region_codes map in modules/naming/main.tf. Add a code there to use a new region."
  }
}

variable "environment" {
  description = "Environment component of resource names."
  type        = string

  validation {
    condition     = contains(["prod", "dev", "test"], var.environment)
    error_message = "environment must be prod, dev, or test."
  }
}

variable "instance" {
  description = "Three-digit instance component of resource names."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{3}$", var.instance))
    error_message = "instance must be three digits, for example, 001."
  }
}
