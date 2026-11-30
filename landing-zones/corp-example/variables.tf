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
  description = "Send the app subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub. That's the only way out to the internet, because the subnet has no default outbound access. Turn on enable_firewall in 20-connectivity first: the plan fails if the firewall doesn't exist. See docs/adr/0010."
  type        = bool
  default     = false
}

variable "vpn_client_address_pool" {
  description = "IP range of the hub's point-to-site VPN clients, from the vpn_client_address_pool output of 20-connectivity. Set it when route_internet_through_hub_firewall is true, so replies to VPN users go straight to the VPN gateway instead of the firewall. Needs use_hub_gateway = true. See docs/adr/0011."
  type        = string
  default     = null
}

variable "use_hub_gateway" {
  description = "Send traffic for on-premises networks through the hub's VPN or ExpressRoute gateway. Set it to true only after you turn on a gateway in 20-connectivity: Azure rejects the peering when the hub has no gateway."
  type        = bool
  default     = false
}

variable "spoke_dns_mode" {
  description = "How the spoke resolves the hub's private DNS zones: links (free, Azure resources only) or resolver (needed for VPN users and offices, and needs enable_private_dns_resolver in 20-connectivity). Restart VMs after a change. See docs/adr/0009."
  type        = string
  default     = "links"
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
