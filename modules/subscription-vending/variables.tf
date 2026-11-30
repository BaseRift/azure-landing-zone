variable "workload_subscription_id" {
  description = "ID of the workload subscription for this landing zone. 30-governance places it in its management group through landing_zone_subscriptions. Apply that first."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$", var.workload_subscription_id))
    error_message = "workload_subscription_id must be a GUID in lowercase. The vending module requires lowercase."
  }
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription that holds the hub network. The module creates the hub side of the peering and the DNS zone links there."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.connectivity_subscription_id))
    error_message = "connectivity_subscription_id must be a GUID."
  }

  validation {
    condition     = lower(var.connectivity_subscription_id) != lower(var.workload_subscription_id)
    error_message = "connectivity_subscription_id must differ from workload_subscription_id. A spoke can't live in the hub's subscription."
  }
}

variable "workload" {
  description = "Workload component of resource names, for example, corp-example. workloads/ layers use the same value to find this spoke."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,22}[a-z0-9])?$", var.workload))
    error_message = "workload must be 1 to 24 lowercase letters, numbers, or hyphens, and can't start or end with a hyphen."
  }
}

variable "location" {
  description = "Azure region for the spoke network, for example, polandcentral. Use the hub's region: peering across regions costs more."
  type        = string
}

variable "environment" {
  description = "Environment component of the spoke's resource names."
  type        = string
}

variable "instance" {
  description = "Three-digit instance component of the spoke's resource names."
  type        = string
}

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "owner can't be empty."
  }
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "address_space" {
  description = "IP range of the spoke network. It must sit inside the hub's address_space in 20-connectivity, outside the hub's first /22, and must not overlap any other spoke."
  type        = string

  validation {
    condition     = can(cidrhost(var.address_space, 0)) && try(tonumber(split("/", var.address_space)[1]) <= 26, false)
    error_message = "address_space must be a CIDR range of /26 or larger, for example, 10.0.4.0/24."
  }
}

variable "subnets" {
  description = "Subnets of the spoke, keyed by the name part, for example, app becomes snet-<workload>-app-<suffix>. Each subnet gets its own network security group and, when route_internet_through_hub_firewall is true, its own route table. netnum picks the block: 0 is the first /prefix_length block of address_space, 1 the next. Changing a key or netnum re-creates the subnet."
  type = map(object({
    netnum        = number
    prefix_length = optional(number, 26)
  }))
  default  = { app = { netnum = 0 } }
  nullable = false

  validation {
    condition     = length(var.subnets) > 0 && alltrue([for k in keys(var.subnets) : can(regex("^[a-z0-9]([a-z0-9-]{0,14}[a-z0-9])?$", k))])
    error_message = "subnets needs at least one subnet, and each key must be 1 to 16 lowercase letters, numbers, or hyphens."
  }

  validation {
    condition = alltrue([
      for s in values(var.subnets) :
      s.netnum >= 0 && s.prefix_length <= 29 && s.prefix_length >= try(tonumber(split("/", var.address_space)[1]), 0)
    ])
    error_message = "Each subnet needs a netnum of 0 or more, and a prefix_length between the address_space prefix and 29. Azure's smallest subnet is /29."
  }

  validation {
    condition = length(distinct([
      for s in values(var.subnets) : cidrsubnet(var.address_space, s.prefix_length - tonumber(split("/", var.address_space)[1]), s.netnum)
    ])) == length(var.subnets)
    error_message = "Two subnets have the same address range. Give each one a different netnum."
  }
}

variable "route_internet_through_hub_firewall" {
  description = "Send every subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub. That's the only way out to the internet, because the subnets have no default outbound access. Turn on enable_firewall in 20-connectivity first: the plan fails if the firewall doesn't exist. See docs/adr/0010."
  type        = bool
  default     = false
}

variable "vpn_client_address_pool" {
  description = "IP range of the hub's point-to-site VPN clients, from the vpn_client_address_pool output of 20-connectivity. Set it when route_internet_through_hub_firewall is true, so replies to VPN users go straight to the VPN gateway instead of the firewall. Needs use_hub_gateway = true. See docs/adr/0011."
  type        = string
  default     = null

  validation {
    condition     = var.vpn_client_address_pool == null || can(cidrhost(var.vpn_client_address_pool, 0))
    error_message = "vpn_client_address_pool must be null or a CIDR range, for example, 172.16.200.0/24."
  }

  validation {
    condition     = var.vpn_client_address_pool == null || var.use_hub_gateway
    error_message = "vpn_client_address_pool needs use_hub_gateway = true, because the route's next hop is the hub's VPN gateway."
  }
}

variable "use_hub_gateway" {
  description = "Send traffic for on-premises networks through the hub's VPN or ExpressRoute gateway. Set it to true only after you turn on a gateway in 20-connectivity: Azure rejects the peering when the hub has no gateway."
  type        = bool
  default     = false
}

variable "spoke_dns_mode" {
  description = "How the spoke resolves the hub's private DNS zones. links: link the spoke to every hub zone; free, but only Azure resources can use it. resolver: use the hub's DNS Private Resolver as the spoke's DNS server; needed when VPN users or offices must resolve private endpoints, and needs enable_private_dns_resolver in 20-connectivity. Restart VMs after a change. See docs/adr/0009."
  type        = string
  default     = "links"

  validation {
    condition     = contains(["links", "resolver"], var.spoke_dns_mode)
    error_message = "spoke_dns_mode must be links or resolver."
  }
}

variable "enable_vm_dns_registration" {
  description = "Link the spoke to the hub's autoregistration zone, so its VMs get DNS names such as <computer-name>.<location>.azure.local. Links are free. A zone allows 100 autoregistration links."
  type        = bool
  default     = true
}

variable "hub" {
  description = "Where to find the hub that 20-connectivity builds. The hub is in the spoke's region. Leave a name null to build it from modules/naming with the hub's environment and instance, which is right unless you renamed the hub."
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

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}
