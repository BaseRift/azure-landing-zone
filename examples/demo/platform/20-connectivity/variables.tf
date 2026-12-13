variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant, and VPN users sign in to it."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription that holds the hub network and the private DNS zones."
  type        = string
}

# Passed to modules/connectivity, which validates them and documents each one.

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string
}

variable "location" {
  description = "Azure region for the hub network."
  type        = string
  default     = "polandcentral"
}

variable "environment" {
  description = "Environment component of resource names."
  type        = string
  default     = "prod"
}

variable "instance" {
  description = "Three-digit instance component of resource names."
  type        = string
  default     = "001"
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "address_space" {
  description = "IP range for the hub and all spoke networks in this region."
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_private_dns_zones" {
  description = "Create the Azure Private Link private DNS zones, linked to the hub. On by default, because 30-governance and private endpoints need them. Costs about USD 19 a month."
  type        = bool
  default     = true
}

variable "enable_firewall" {
  description = "Create Azure Firewall and its egress rules. Adds significant monthly cost."
  type        = bool
  default     = false
}

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier: Basic, Standard, or Premium."
  type        = string
  default     = "Basic"
}

variable "enable_bastion" {
  description = "Create Azure Bastion. Adds significant monthly cost."
  type        = bool
  default     = false
}

variable "bastion_sku" {
  description = "Azure Bastion SKU: Basic, Standard, or Premium."
  type        = string
  default     = "Basic"
}

variable "enable_vpn_gateway" {
  description = "Create a VPN gateway. Adds significant monthly cost."
  type        = bool
  default     = false
}

variable "enable_vpn_point_to_site" {
  description = "Let users connect with the Azure VPN Client and Microsoft Entra ID sign-in. Needs enable_vpn_gateway."
  type        = bool
  default     = false
}

variable "vpn_client_address_pool" {
  description = "IP range for point-to-site VPN clients."
  type        = string
  default     = "172.16.200.0/24"
}

variable "enable_expressroute_gateway" {
  description = "Create an ExpressRoute gateway. Adds significant monthly cost."
  type        = bool
  default     = false
}

variable "enable_ddos_protection" {
  description = "Create an Azure DDoS Network Protection plan. Costs about USD 3,000 a month."
  type        = bool
  default     = false
}

variable "enable_private_dns_resolver" {
  description = "Create Azure DNS Private Resolver. Costs USD 180 a month."
  type        = bool
  default     = false
}

variable "enable_application_gateway" {
  description = "Create Application Gateway v2 to publish application_gateway_sites. Adds significant monthly cost."
  type        = bool
  default     = false
}

variable "application_gateway_sku" {
  description = "Application Gateway SKU: Standard_v2 or WAF_v2."
  type        = string
  default     = "Standard_v2"
}

variable "application_gateway_max_capacity" {
  description = "Most instances that Application Gateway scales out to."
  type        = number
  default     = 2
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in."
  type        = bool
  default     = false
}

variable "application_gateway_sites" {
  description = "Web apps that Application Gateway publishes, keyed by a short site name. See modules/connectivity for the fields."
  type = map(object({
    backend_fqdn = string
    host_names   = optional(list(string), [])
    probe_path   = optional(string, "/")
  }))
  default = {}
}
