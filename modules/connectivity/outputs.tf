output "resource_group_name" {
  description = "Name of the hub resource group."
  value       = module.resource_group["hub"].name
}

output "dns_resource_group_name" {
  description = "Name of the resource group that holds the private DNS zones. The Deploy-Private-DNS-Zones policy in the governance layer points at it."
  value       = module.resource_group["dns"].name
}

output "hub_virtual_network_id" {
  description = "Resource ID of the hub virtual network. Spokes peer with it."
  value       = module.hub.virtual_network_resource_ids[local.hub_key]
}

output "hub_virtual_network_name" {
  description = "Name of the hub virtual network."
  value       = module.hub.virtual_network_resource_names[local.hub_key]
}

output "firewall_private_ip_address" {
  description = "Private IP address of Azure Firewall, the next hop for spoke route tables. Null when enable_firewall is false."
  value       = try(module.hub.firewall_private_ip_addresses[local.hub_key], null)
}

output "vpn_client_address_pool" {
  description = "IP range of point-to-site VPN clients. Spokes that route through the hub firewall need a route for it. Null when enable_vpn_point_to_site is false."
  value       = var.enable_vpn_point_to_site ? var.vpn_client_address_pool : null
}

output "private_dns_zone_resource_ids" {
  description = "Resource IDs of the Private Link private DNS zones, keyed by the module's zone key. Empty when enable_private_dns_zones is false."
  value       = try(module.hub.private_dns_zone_resource_ids[local.hub_key], {})
}

output "dns_resolver_inbound_ip_addresses" {
  description = "IP addresses of the DNS Private Resolver inbound endpoints. Spokes use them as their DNS servers, and on-premises DNS servers can forward to them. Empty when enable_private_dns_resolver is false."
  value       = try(module.hub.dns_resolver_inbound_endpoint_ip_addresses[local.hub_key], {})
}

output "application_gateway_public_ip_address" {
  description = "Public IP address of Application Gateway. Point your domain's DNS A record at it. Null when enable_application_gateway is false."
  value       = try(module.application_gateway[0].public_ip_addresses["public"].ip_address, null)
}
output "firewall_name" {
  description = "Name of Azure Firewall. Spokes look it up by name to route through it. Null when enable_firewall is false."
  value       = var.enable_firewall ? module.naming.platform_names.hub_firewall : null
}

output "application_gateway_name" {
  description = "Name of Application Gateway. Null when enable_application_gateway is false."
  value       = var.enable_application_gateway ? local.application_gateway_name : null
}
