variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription that holds the hub network."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", var.connectivity_subscription_id))
    error_message = "connectivity_subscription_id must be a lowercase GUID."
  }
}

variable "location" {
  description = "Azure region of the hub, for example, polandcentral. modules/naming turns it into the region code in the hub's names."
  type        = string
}

variable "hub" {
  description = "Where to find the hub that 20-connectivity builds. The same shape as the hub input of modules/subscription-vending, so a caller can pass one value to both. Leave a name null to build it from modules/naming with the hub's environment and instance."
  type = object({
    environment             = optional(string, "prod")
    instance                = optional(string, "001")
    resource_group_name     = optional(string)
    virtual_network_name    = optional(string)
    dns_resource_group_name = optional(string)
    firewall_name           = optional(string)
    dns_resolver_name       = optional(string)
    vm_dns_zone_name        = optional(string)
  })
  default  = {}
  nullable = false
}
