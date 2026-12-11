# A data-only module: it reports which shared features the hub has, so a
# landing zone follows 20-connectivity instead of repeating its flags.
# See docs/adr/0023.

module "hub_naming" {
  source = "../naming"

  location    = var.location
  environment = var.hub.environment
  instance    = var.hub.instance
}

locals {
  hub_names = module.hub_naming.platform_names

  resource_group_name = coalesce(var.hub.resource_group_name, local.hub_names.hub_resource_group)
  firewall_name       = coalesce(var.hub.firewall_name, local.hub_names.hub_firewall)
  dns_resolver_name   = coalesce(var.hub.dns_resolver_name, local.hub_names.hub_dns_resolver)

  resource_group_id = provider::azapi::subscription_resource_id(var.connectivity_subscription_id, "Microsoft.Resources/resourceGroups", [local.resource_group_name])
}

# Lists, not single lookups: a list returns nothing when the feature is off,
# while a lookup by name fails the plan.
data "azapi_resource_list" "firewalls" {
  type      = "Microsoft.Network/azureFirewalls@2024-05-01"
  parent_id = local.resource_group_id
  response_export_values = {
    names = "value[].name"
  }
}

data "azapi_resource_list" "gateways" {
  type      = "Microsoft.Network/virtualNetworkGateways@2024-05-01"
  parent_id = local.resource_group_id
  response_export_values = {
    gateways = "value[].{name: name, type: properties.gatewayType, vpn_client_address_pools: properties.vpnClientConfiguration.vpnClientAddressPool.addressPrefixes}"
  }
}

data "azapi_resource_list" "dns_resolvers" {
  type      = "Microsoft.Network/dnsResolvers@2022-07-01"
  parent_id = local.resource_group_id
  response_export_values = {
    names = "value[].name"
  }
}

locals {
  # JMESPath returns null, not an empty list, when the hub has none.
  firewall_names     = coalesce(data.azapi_resource_list.firewalls.output.names, [])
  gateways           = coalesce(data.azapi_resource_list.gateways.output.gateways, [])
  dns_resolver_names = coalesce(data.azapi_resource_list.dns_resolvers.output.names, [])

  vpn_client_address_pools = flatten([
    for gateway in local.gateways : coalesce(gateway.vpn_client_address_pools, []) if gateway.type == "Vpn"
  ])
}
