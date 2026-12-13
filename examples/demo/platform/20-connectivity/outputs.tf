output "resource_group_name" {
  description = "Name of the hub resource group."
  value       = module.connectivity.resource_group_name
}

output "dns_resource_group_name" {
  description = "Name of the resource group that holds the private DNS zones."
  value       = module.connectivity.dns_resource_group_name
}

output "hub_virtual_network_id" {
  description = "Resource ID of the hub virtual network."
  value       = module.connectivity.hub_virtual_network_id
}

output "hub_virtual_network_name" {
  description = "Name of the hub virtual network."
  value       = module.connectivity.hub_virtual_network_name
}

output "firewall_private_ip_address" {
  description = "Private IP address of Azure Firewall. Null when enable_firewall is false."
  value       = module.connectivity.firewall_private_ip_address
}

output "vpn_client_address_pool" {
  description = "IP range of point-to-site VPN clients. Null when enable_vpn_point_to_site is false."
  value       = module.connectivity.vpn_client_address_pool
}

output "private_dns_zone_resource_ids" {
  description = "Resource IDs of the Private Link private DNS zones."
  value       = module.connectivity.private_dns_zone_resource_ids
}

output "dns_resolver_inbound_ip_addresses" {
  description = "IP addresses of the DNS Private Resolver inbound endpoints."
  value       = module.connectivity.dns_resolver_inbound_ip_addresses
}

output "application_gateway_public_ip_address" {
  description = "Public IP address of Application Gateway. Point your domain's DNS A record at it. Null when enable_application_gateway is false."
  value       = module.connectivity.application_gateway_public_ip_address
}
