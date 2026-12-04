# Everything a spoke needs to attach to the hub lives in the shared module:
# peering, DNS, egress routes, names, and tags. This file only says how the
# corp example differs. See docs/adr/0012.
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

  route_internet_through_hub_firewall = var.route_internet_through_hub_firewall
  vpn_client_address_pool             = var.vpn_client_address_pool
  use_hub_gateway                     = var.use_hub_gateway
  spoke_dns_mode                      = var.spoke_dns_mode
  enable_vm_dns_registration          = var.enable_vm_dns_registration

  enable_telemetry = var.enable_telemetry
}
