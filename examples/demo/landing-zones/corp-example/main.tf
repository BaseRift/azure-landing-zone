# Everything a spoke needs to attach to the hub lives in the shared module:
# peering, DNS, egress routes, names, and tags. This file only says how the
# corp example differs. See docs/adr/0012.

# The hub's features are switched only in 20-connectivity. The spoke reads
# what the hub has, so turning a feature on or off there can't leave a spoke
# pointing at a missing firewall or gateway. See docs/adr/0023.
module "hub" {
  source = "../../../../modules/hub-lookup"

  connectivity_subscription_id = var.connectivity_subscription_id
  location                     = var.location
}

locals {
  route_internet_through_hub_firewall = var.route_internet_through_hub_firewall && module.hub.has_firewall
  use_hub_gateway                     = var.use_hub_gateway && module.hub.has_gateway

  # Replies to VPN users need this route only when 0.0.0.0/0 goes to the
  # firewall. See docs/adr/0011.
  vpn_client_address_pool = local.route_internet_through_hub_firewall && local.use_hub_gateway ? module.hub.vpn_client_address_pool : null

  spoke_dns_mode = var.spoke_dns_mode != "auto" ? var.spoke_dns_mode : (module.hub.has_dns_resolver ? "resolver" : "links")
}

module "vending" {
  source = "../../../../modules/subscription-vending"

  workload_subscription_id     = var.workload_subscription_id
  connectivity_subscription_id = var.connectivity_subscription_id

  workload    = var.workload
  location    = var.location
  environment = var.environment
  instance    = var.instance
  owner       = var.owner
  tags        = var.tags

  # One app subnet, the first /26 of the address space.
  address_space = var.address_space
  subnets = {
    app = { netnum = 0 }
  }

  route_internet_through_hub_firewall = local.route_internet_through_hub_firewall
  vpn_client_address_pool             = local.vpn_client_address_pool
  use_hub_gateway                     = local.use_hub_gateway
  spoke_dns_mode                      = local.spoke_dns_mode
  enable_vm_dns_registration          = var.enable_vm_dns_registration

  enable_telemetry = var.enable_telemetry
}
