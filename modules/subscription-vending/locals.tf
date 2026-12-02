locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.
  abbr = module.naming.abbreviations

  # The hub keeps its own environment and instance, so a dev spoke still finds
  # the prod hub. modules/naming holds the names that 20-connectivity builds.
  hub_names = module.hub_naming.platform_names
  hub = {
    resource_group_name     = coalesce(var.hub.resource_group_name, local.hub_names.hub_resource_group)
    virtual_network_name    = coalesce(var.hub.virtual_network_name, local.hub_names.hub_virtual_network)
    dns_resource_group_name = coalesce(var.hub.dns_resource_group_name, local.hub_names.hub_dns_resource_group)
    firewall_name           = coalesce(var.hub.firewall_name, local.hub_names.hub_firewall)
    dns_resolver_name       = coalesce(var.hub.dns_resolver_name, local.hub_names.hub_dns_resolver)
    # The hub module names its autoregistration zone <location>.azure.local.
    vm_dns_zone_name = coalesce(var.hub.vm_dns_zone_name, "${var.location}.azure.local")
  }

  # azapi finds a resource by the full ID of its parent. Build each hub scope
  # once, so the lookups in main.tf read by name.
  hub_resource_group_id     = provider::azapi::subscription_resource_id(var.connectivity_subscription_id, "Microsoft.Resources/resourceGroups", [local.hub.resource_group_name])
  hub_dns_resource_group_id = provider::azapi::subscription_resource_id(var.connectivity_subscription_id, "Microsoft.Resources/resourceGroups", [local.hub.dns_resource_group_name])
  hub_dns_resolver_id       = provider::azapi::resource_group_resource_id(var.connectivity_subscription_id, local.hub.resource_group_name, "Microsoft.Network/dnsResolvers", [local.hub.dns_resolver_name])

  # workloads/ layers look these up by name, so modules/naming holds the one copy.
  spoke_names           = module.naming.spoke_names
  resource_group_name   = local.spoke_names.network_resource_group
  virtual_network_name  = local.spoke_names.virtual_network
  peering_to_hub_name   = local.spoke_names.peering_to_hub
  peering_from_hub_name = local.spoke_names.peering_from_hub

  # The subnet key is part of every name, and the vending module's NSG and
  # route table keys, so each subnet has its own of both.
  address_space_prefix_length = tonumber(split("/", var.address_space)[1])
  subnets = {
    for key, subnet in var.subnets : key => {
      name                        = local.spoke_names.subnets[key].subnet
      network_security_group_name = local.spoke_names.subnets[key].network_security_group
      route_table_name            = local.spoke_names.subnets[key].route_table
      address_prefix              = cidrsubnet(var.address_space, subnet.prefix_length - local.address_space_prefix_length, subnet.netnum)
    }
  }

  # A link name must be unique only in its zone, so one name serves every zone.
  dns_link_name = local.spoke_names.dns_link

  # In links mode, the spoke needs the VM zone link to resolve VM names, even
  # with registration off.
  vm_dns_link_enabled = var.enable_vm_dns_registration || var.spoke_dns_mode == "links"

  # Every hub zone except the VM zone, which gets its own link with
  # registration. Keyed by zone name, so adding a zone adds one link.
  hub_dns_zone_ids = var.spoke_dns_mode == "links" ? {
    for name in data.azapi_resource_list.hub_dns_zones[0].output.names :
    name => provider::azapi::resource_group_resource_id(
      var.connectivity_subscription_id,
      local.hub.dns_resource_group_name,
      "Microsoft.Network/privateDnsZones",
      [name],
    ) if name != local.hub.vm_dns_zone_name
  } : {}

  # An empty list means Azure's default DNS, which answers from linked zones.
  dns_servers = var.spoke_dns_mode == "resolver" ? [
    data.azapi_resource.hub_dns_resolver_inbound[0].output.ip_configurations[0].privateIpAddress
  ] : []

  # Map keys for the vending module's inputs. Its outputs use the same keys.
  vnet_key = "spoke"
  rg_key   = "network"

  # One route is enough: the peering's routes for the hub range are more
  # specific than 0.0.0.0/0, so Bastion, DNS, and other hub traffic still
  # goes direct and returns the same way.
  egress_routes = var.route_internet_through_hub_firewall ? merge(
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
        name                   = "${local.abbr.route}-vpn-clients-to-hub-gateway"
        address_prefix         = var.vpn_client_address_pool
        next_hop_type          = "VirtualNetworkGateway"
        next_hop_in_ip_address = null
      }
    },
  ) : {}

  route_tables = var.route_internet_through_hub_firewall ? {
    for key, subnet in local.subnets : key => {
      name               = subnet.route_table_name
      location           = var.location
      resource_group_key = local.rg_key
      tags               = local.tags
      # Off, so a future gateway's learned routes can't bypass the firewall.
      bgp_route_propagation_enabled = false
      routes                        = local.egress_routes
    }
  } : {}

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "landing-zones/${var.workload}"
    owner      = var.owner
  })
}
