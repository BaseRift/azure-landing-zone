locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.
  abbr        = module.naming.abbreviations
  name_suffix = module.naming.name_suffix

  # workloads/ layers look these up by name. Keep them in step.
  resource_group_name    = "${local.abbr.resource_group}-${var.workload}-network-${local.name_suffix}"
  virtual_network_name   = "${local.abbr.virtual_network}-${var.workload}-${local.name_suffix}"
  app_subnet_name        = "${local.abbr.subnet}-${var.workload}-app-${local.name_suffix}"
  app_nsg_name           = "${local.abbr.network_security_group}-${var.workload}-app-${local.name_suffix}"
  peering_to_hub_name    = "${local.abbr.virtual_network_peering}-${var.workload}-to-hub-${local.name_suffix}"
  peering_from_hub_name  = "${local.abbr.virtual_network_peering}-hub-to-${var.workload}-${local.name_suffix}"
  app_route_table_name   = "${local.abbr.route_table}-${var.workload}-app-${local.name_suffix}"
  app_subnet_prefix      = cidrsubnet(var.address_space, 26 - tonumber(split("/", var.address_space)[1]), 0)
  hub_virtual_network_id = data.azapi_resource.hub_virtual_network.id

  # A link name must be unique only in its zone, so one name serves every zone.
  dns_link_name    = "${local.abbr.private_dns_zone_virtual_link}-${var.workload}-${local.name_suffix}"
  vm_dns_link_name = local.dns_link_name

  # In links mode, the spoke needs the VM zone link to resolve VM names, even
  # with registration off.
  vm_dns_link_enabled = var.enable_vm_dns_registration || var.spoke_dns_mode == "links"

  # Every hub zone except the VM zone, which gets its own link with
  # registration. Keyed by zone name, so adding a zone adds one link.
  hub_dns_zone_ids = var.spoke_dns_mode == "links" ? {
    for name in data.azapi_resource_list.hub_dns_zones[0].output.names :
    name => provider::azapi::resource_group_resource_id(
      var.connectivity_subscription_id,
      var.hub_dns_resource_group_name,
      "Microsoft.Network/privateDnsZones",
      [name],
    ) if name != var.vm_dns_zone_name
  } : {}

  # An empty list means Azure's default DNS, which answers from linked zones.
  dns_servers = var.spoke_dns_mode == "resolver" ? [
    data.azapi_resource.hub_dns_resolver_inbound[0].output.ip_configurations[0].privateIpAddress
  ] : []

  # Map keys for the vending module's inputs. Its outputs use the same keys.
  vnet_key = "spoke"
  rg_key   = "network"
  nsg_key  = "app"
  rt_key   = "app"

  # One route is enough: the peering's routes for the hub range are more
  # specific than 0.0.0.0/0, so Bastion, DNS, and other hub traffic still
  # goes direct and returns the same way.
  app_route_tables = var.route_internet_through_hub_firewall ? {
    (local.rt_key) = {
      name               = local.app_route_table_name
      location           = var.location
      resource_group_key = local.rg_key
      tags               = local.tags
      # Off, so a future gateway's learned routes can't bypass the firewall.
      bgp_route_propagation_enabled = false
      routes = merge(
        {
          internet = {
            name                   = "${local.abbr.route}-internet-to-hub-firewall"
            address_prefix         = "0.0.0.0/0"
            next_hop_type          = "VirtualAppliance"
            next_hop_in_ip_address = data.azapi_resource.hub_firewall[0].output.private_ip_address
          }
        },
        # Without this route, replies to VPN clients follow 0.0.0.0/0 to the
        # firewall, which drops them because it never saw the request.
        var.vpn_client_address_pool == null ? {} : {
          vpn_clients = {
            name           = "${local.abbr.route}-vpn-clients-to-hub-gateway"
            address_prefix = var.vpn_client_address_pool
            next_hop_type  = "VirtualNetworkGateway"
          }
        },
      )
    }
  } : {}

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "landing-zones/${var.workload}"
    owner      = var.owner
  })
}
