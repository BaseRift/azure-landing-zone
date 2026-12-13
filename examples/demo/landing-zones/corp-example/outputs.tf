output "resource_group_name" {
  description = "Name of the resource group that holds the spoke network."
  value       = module.vending.resource_group_name
}

output "virtual_network_id" {
  description = "Resource ID of the spoke network."
  value       = module.vending.virtual_network_id
}

output "virtual_network_name" {
  description = "Name of the spoke network."
  value       = module.vending.virtual_network_name
}

output "app_subnet_id" {
  description = "Resource ID of the app subnet. workloads/ layers put their VMs here."
  value       = module.vending.subnet_ids["app"]
}

output "app_subnet_name" {
  description = "Name of the app subnet."
  value       = module.vending.subnet_names["app"]
}

output "spoke_dns_mode" {
  description = "How the spoke resolves the hub's private DNS zones: links or resolver."
  value       = module.vending.spoke_dns_mode
}

output "dns_servers" {
  description = "DNS servers of the spoke. The inbound IP of the hub resolver, or empty for Azure's default DNS."
  value       = module.vending.dns_servers
}

output "hub_dns_zone_link_count" {
  description = "Number of hub zones this spoke links to, besides the VM zone. Compare it with the zone count in the hub. 0 in resolver mode."
  value       = module.vending.hub_dns_zone_link_count
}

output "vm_dns_zone_name" {
  description = "Zone that VMs in this spoke register in. Null when enable_vm_dns_registration is false."
  value       = module.vending.vm_dns_zone_name
}

output "app_network_security_group_id" {
  description = "Resource ID of the network security group on the app subnet."
  value       = module.vending.network_security_group_ids["app"]
}

output "hub_features" {
  description = "What the spoke found in the hub, and what it uses. Check it in the plan after you change a feature in 20-connectivity."
  value = {
    hub_has_firewall                    = module.hub.has_firewall
    hub_has_gateway                     = module.hub.has_gateway
    hub_has_dns_resolver                = module.hub.has_dns_resolver
    route_internet_through_hub_firewall = local.route_internet_through_hub_firewall
    use_hub_gateway                     = local.use_hub_gateway
    vpn_client_address_pool             = local.vpn_client_address_pool
    spoke_dns_mode                      = local.spoke_dns_mode
  }
}
