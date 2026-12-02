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

variable "landing_zone" {
  description = "Name of a landing zone, for example, `corp`. The module then returns the names of its spoke network. Leave it `null` in layers that don't need them."
  type        = string
  default     = null

  validation {
    condition     = var.landing_zone == null || can(regex("^[a-z0-9]([a-z0-9-]{0,22}[a-z0-9])?$", var.landing_zone))
    error_message = "landing_zone must be 1 to 24 lowercase letters, numbers, or hyphens, and can't start or end with a hyphen."
  }
}

variable "subnet_keys" {
  description = "Subnet keys of the landing zone, for example, `[\"app\"]`. The module returns a subnet, NSG, and route table name for each key."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for key in var.subnet_keys : can(regex("^[a-z0-9]([a-z0-9-]{0,22}[a-z0-9])?$", key))])
    error_message = "Each subnet key must be 1 to 24 lowercase letters, numbers, or hyphens, and can't start or end with a hyphen."
  }
}
