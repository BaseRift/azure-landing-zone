variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription that holds the hub network and the private DNS zones. 30-governance places it in the alz-connectivity management group."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.connectivity_subscription_id))
    error_message = "connectivity_subscription_id must be a GUID."
  }
}

variable "location" {
  description = "Azure region for the hub network, for example, polandcentral."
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
  description = "IP range for the hub and all spoke networks in this region. The hub takes the first /22, and the module carves the hub subnets from it. Don't overlap any network you may connect later, such as on-premises or another cloud."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.address_space, 0)) && try(tonumber(split("/", var.address_space)[1]) <= 22, false)
    error_message = "address_space must be a CIDR range of /22 or larger, for example, 10.0.0.0/16."
  }
}

variable "enable_private_dns_zones" {
  description = "Create the Azure Private Link private DNS zones, linked to the hub. Private endpoints in every landing zone register in these zones."
  type        = bool
  default     = true
}

variable "enable_firewall" {
  description = "Create Azure Firewall, a firewall policy, and egress rules in the hub, so spokes can reach the internet. Adds significant monthly cost. See README.md."
  type        = bool
  default     = false
}

variable "firewall_sku_tier" {
  description = "Azure Firewall SKU tier: Basic, Standard, or Premium. Used only when enable_firewall is true. Basic costs about a third of Standard and handles up to 250 Mbps, which covers a small company. Choose Standard for DNS proxy, FQDNs in network rules, or threat intelligence that blocks traffic. Changing the tier can re-create the firewall and its public IPs, so check the plan."
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.firewall_sku_tier)
    error_message = "firewall_sku_tier must be Basic, Standard, or Premium."
  }
}

variable "enable_bastion" {
  description = "Create Azure Bastion in the hub for secure access to virtual machines. Adds significant monthly cost. See README.md."
  type        = bool
  default     = false
}

variable "bastion_sku" {
  description = "Azure Bastion SKU: Basic, Standard, or Premium. Used only when enable_bastion is true. Basic covers portal access for a small team. Changing the SKU later re-creates Bastion, because the hub module replaces it on any SKU change. Poland Central doesn't offer the free Developer SKU."
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.bastion_sku)
    error_message = "bastion_sku must be Basic, Standard, or Premium."
  }
}

variable "enable_vpn_gateway" {
  description = "Create a VPN gateway in the hub for site-to-site or point-to-site VPN. Adds significant monthly cost. See README.md."
  type        = bool
  default     = false
}

variable "enable_vpn_point_to_site" {
  description = "Let users connect to the hub from their own devices through the VPN gateway, with the Azure VPN Client and Microsoft Entra ID sign-in. Needs enable_vpn_gateway. No extra gateway cost beyond small per-connection charges. See README.md and docs/adr/0011."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_vpn_point_to_site || var.enable_vpn_gateway
    error_message = "enable_vpn_point_to_site needs enable_vpn_gateway = true."
  }
}

variable "vpn_client_address_pool" {
  description = "IP range that the VPN gateway gives to point-to-site clients. Don't overlap address_space or the home and office networks your users connect from. Used only when enable_vpn_point_to_site is true."
  type        = string
  default     = "172.16.200.0/24"

  validation {
    condition     = can(cidrhost(var.vpn_client_address_pool, 0))
    error_message = "vpn_client_address_pool must be a CIDR range, for example, 172.16.200.0/24."
  }
}

variable "enable_expressroute_gateway" {
  description = "Create an ExpressRoute gateway in the hub. Adds significant monthly cost, and you need an ExpressRoute circuit to use it. See README.md."
  type        = bool
  default     = false
}

variable "enable_ddos_protection" {
  description = "Create an Azure DDoS Network Protection plan and attach it to the hub. Costs about USD 3,000 a month. See README.md."
  type        = bool
  default     = false
}

variable "enable_private_dns_resolver" {
  description = "Create Azure DNS Private Resolver with an inbound endpoint, so VPN users, offices, and on-premises networks can resolve the private DNS zones. Landing zones use it with spoke_dns_mode = resolver. Costs USD 180 a month. See README.md and docs/adr/0009."
  type        = bool
  default     = false
}

variable "enable_application_gateway" {
  description = "Create Azure Application Gateway v2 in the hub, with a public IP, to publish the web apps in application_gateway_sites to the internet. Adds significant monthly cost. See README.md and docs/adr/0018."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_application_gateway || length(var.application_gateway_sites) > 0
    error_message = "enable_application_gateway needs at least one entry in application_gateway_sites, because Azure rejects a gateway without a listener."
  }
}

variable "application_gateway_sku" {
  description = "Application Gateway SKU: Standard_v2 or WAF_v2. Used only when enable_application_gateway is true. WAF_v2 adds a web application firewall policy in Prevention mode, and costs about 2.5 times as much. Basic isn't offered, because it's still in preview. See README.md."
  type        = string
  default     = "Standard_v2"

  validation {
    condition     = contains(["Standard_v2", "WAF_v2"], var.application_gateway_sku)
    error_message = "application_gateway_sku must be Standard_v2 or WAF_v2."
  }
}

variable "application_gateway_max_capacity" {
  description = "Most instances that Application Gateway scales out to, from 2 to 125. The minimum is 0, so an idle gateway pays only its fixed price. Used only when enable_application_gateway is true."
  type        = number
  default     = 2

  validation {
    condition     = var.application_gateway_max_capacity >= 2 && var.application_gateway_max_capacity <= 125
    error_message = "application_gateway_max_capacity must be from 2 to 125."
  }
}

variable "application_gateway_sites" {
  description = <<-EOT
    Web apps that Application Gateway publishes on HTTP port 80, keyed by a short site name. For each site:
    - backend_fqdn: the app's host name, for example, app-corp-example-web-prod-plc-001.azurewebsites.net. The gateway resolves it through the hub's private DNS zones, so it reaches the app's private endpoint, and connects with HTTPS.
    - host_names: the public host names this site answers to. Leave it empty for at most one site, which then answers every request that no other site matches.
    - probe_path: the path the health probe requests, "/" by default.
  EOT
  type = map(object({
    backend_fqdn = string
    host_names   = optional(list(string), [])
    probe_path   = optional(string, "/")
  }))
  default = {}

  validation {
    condition     = length([for site in values(var.application_gateway_sites) : site if length(site.host_names) == 0]) <= 1
    error_message = "At most one site in application_gateway_sites can have empty host_names."
  }

  validation {
    condition     = alltrue([for key in keys(var.application_gateway_sites) : can(regex("^[a-z0-9-]{1,40}$", key))])
    error_message = "Each key in application_gateway_sites must be 1 to 40 lowercase letters, numbers, or hyphens."
  }
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}
