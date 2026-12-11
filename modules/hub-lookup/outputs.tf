output "resource_group_name" {
  description = "Name of the hub resource group that the module searched."
  value       = local.resource_group_name
}

output "has_firewall" {
  description = "True when the hub has its Azure Firewall, the one that 20-connectivity creates with enable_firewall."
  value       = contains(local.firewall_names, local.firewall_name)
}

output "has_gateway" {
  description = "True when the hub has a VPN or ExpressRoute gateway, so spokes can use it through gateway transit."
  value       = length(local.gateways) > 0
}

output "vpn_client_address_pool" {
  description = "IP range of the hub's point-to-site VPN clients. Null when the hub has no VPN gateway, or when point-to-site is off."
  value       = try(local.vpn_client_address_pools[0], null)
}

output "has_dns_resolver" {
  description = "True when the hub has its DNS Private Resolver, the one that 20-connectivity creates with enable_private_dns_resolver."
  value       = contains(local.dns_resolver_names, local.dns_resolver_name)
}
