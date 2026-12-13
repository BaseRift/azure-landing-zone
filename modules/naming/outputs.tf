output "region_code" {
  description = "Three-letter code for the region, for example, `plc`."
  value       = local.region_codes[var.location]
}

output "name_suffix" {
  description = "The `<env>-<region>-<instance>` part of a CAF name, for example, `prod-plc-001`. Put the type and workload in front of it."
  value       = local.name_suffix
}

output "name_suffix_without_instance" {
  description = "The `<env>-<region>` part of a CAF name, for example, `prod-plc`. Use it in name templates where a module adds the instance itself, such as `$${sequence}`."
  value       = local.name_suffix_without_instance
}

output "abbreviations" {
  description = "Resource type part of a CAF name, keyed by resource type, for example, `abbreviations.virtual_network` is `vnet`. Most values come from CAF. The rest are this project's choice, for types CAF doesn't list."
  value       = local.abbreviations
}

output "platform_names" {
  description = "Names of platform resources that other layers look up by name: `management_resource_group`, `log_analytics_workspace`, `vm_data_collection_rule`, `ama_managed_identity`, `hub_resource_group`, `hub_dns_resource_group`, `hub_virtual_network`, `hub_firewall`, and `hub_dns_resolver`."
  value       = local.platform_names
}

output "spoke_names" {
  description = "Names of the spoke network of the landing zone you set, or `null` when you set none. `subnets` holds the subnet, NSG, and route table names for each subnet key."
  value       = local.spoke_names
}
