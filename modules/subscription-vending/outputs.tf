output "resource_group_name" {
  description = "Name of the resource group that holds the spoke network."
  value       = local.resource_group_name
}

output "virtual_network_id" {
  description = "Resource ID of the spoke network."
  value       = module.landing_zone.virtual_network_resource_ids[local.vnet_key]
}

output "virtual_network_name" {
  description = "Name of the spoke network."
  value       = local.virtual_network_name
}

output "subnet_ids" {
  description = "Resource IDs of the spoke's subnets, keyed like the subnets input."
  value       = module.landing_zone.virtual_network_subnet_resource_ids[local.vnet_key]
}

output "subnet_names" {
  description = "Names of the spoke's subnets, keyed like the subnets input."
  value       = { for key, subnet in local.subnets : key => subnet.name }
}

output "subnet_address_prefixes" {
  description = "Address ranges of the spoke's subnets, keyed like the subnets input."
  value       = { for key, subnet in local.subnets : key => subnet.address_prefix }
}

output "network_security_group_ids" {
  description = "Resource IDs of the subnets' network security groups, keyed like the subnets input."
  value       = module.landing_zone.network_security_group_resource_ids
}

output "spoke_dns_mode" {
  description = "How the spoke resolves the hub's private DNS zones: links or resolver."
  value       = var.spoke_dns_mode
}

output "dns_servers" {
  description = "DNS servers of the spoke. The inbound IP of the hub resolver, or empty for Azure's default DNS."
  value       = local.dns_servers
}

output "hub_dns_zone_link_count" {
  description = "Number of hub zones this spoke links to, besides the VM zone. Compare it with the zone count in the hub. 0 in resolver mode."
  value       = length(local.hub_dns_zone_ids)
}

output "vm_dns_zone_name" {
  description = "Zone that VMs in this spoke register in. Null when enable_vm_dns_registration is false."
  value       = var.enable_vm_dns_registration ? local.hub.vm_dns_zone_name : null
}
