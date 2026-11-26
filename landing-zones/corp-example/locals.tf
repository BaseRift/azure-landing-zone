locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared part, so every layer uses the same region codes. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  # workloads/ layers look these up by name. Keep them in step.
  resource_group_name    = "rg-${var.workload}-network-${local.name_suffix}"
  virtual_network_name   = "vnet-${var.workload}-${local.name_suffix}"
  app_subnet_name        = "snet-${var.workload}-app-${local.name_suffix}"
  app_nsg_name           = "nsg-${var.workload}-app-${local.name_suffix}"
  peering_to_hub_name    = "peer-${var.workload}-to-hub-${local.name_suffix}"
  peering_from_hub_name  = "peer-hub-to-${var.workload}-${local.name_suffix}"
  app_subnet_prefix      = cidrsubnet(var.address_space, 26 - tonumber(split("/", var.address_space)[1]), 0)
  hub_virtual_network_id = data.azapi_resource.hub_virtual_network.id

  # CAF has no abbreviation for a DNS virtual network link, so vnetlink is
  # this project's choice. A link name must be unique only in its zone, so one
  # name serves every zone.
  dns_link_name    = "vnetlink-${var.workload}-${local.name_suffix}"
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

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "landing-zones/${var.workload}"
    owner      = var.owner
  })
}
