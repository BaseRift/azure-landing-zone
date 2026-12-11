# modules/subscription-vending validates the values it receives, so every
# landing zone shares one set of rules. Only the tenant ID, which the provider
# uses, is checked here.

variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "workload_subscription_id" {
  description = "ID of the workload subscription for this landing zone, in lowercase. 30-governance places it in alz-corp through landing_zone_subscriptions. Apply that first."
  type        = string
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription that holds the hub network. This layer creates the hub side of the peering and the DNS zone links there."
  type        = string
}

variable "workload" {
  description = "Workload component of resource names, for example, corp-example. workloads/ layers use the same value to find this spoke."
  type        = string
  default     = "corp-example"
}

variable "location" {
  description = "Azure region for the spoke network, for example, polandcentral. Use the hub's region: peering across regions costs more."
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

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "address_space" {
  description = "IP range of the spoke network, /26 or larger. It must sit inside the hub's address_space in 20-connectivity, outside the hub's first /22, and must not overlap any other spoke. The app subnet takes the first /26."
  type        = string
  default     = "10.0.4.0/24"
}

variable "route_internet_through_hub_firewall" {
  description = "Send the app subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub, when the hub has one. That's the only way out to the internet, because the subnet has no default outbound access. Set it to false to keep the spoke offline even when the hub has a firewall. See docs/adr/0010."
  type        = bool
  default     = true
}

variable "use_hub_gateway" {
  description = "Send traffic for VPN users and on-premises networks through the hub's VPN or ExpressRoute gateway, when the hub has one. The VPN client range comes from the hub gateway. Set it to false before you remove the hub gateway. See docs/adr/0011."
  type        = bool
  default     = true
}

variable "spoke_dns_mode" {
  description = "How the spoke resolves the hub's private DNS zones: auto (resolver when the hub has a DNS Private Resolver, otherwise links), links (free, Azure resources only), or resolver (needed for VPN users and offices). Restart VMs after a change. See docs/adr/0009."
  type        = string
  default     = "auto"

  validation {
    condition     = contains(["auto", "links", "resolver"], var.spoke_dns_mode)
    error_message = "spoke_dns_mode must be auto, links, or resolver."
  }
}

variable "enable_vm_dns_registration" {
  description = "Link the spoke to the hub's autoregistration zone, so its VMs get DNS names such as <computer-name>.polandcentral.azure.local. Links are free. A zone allows 100 autoregistration links."
  type        = bool
  default     = true
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}
