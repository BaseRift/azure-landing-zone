output "resource_group_name" {
  description = "Name of the management resource group."
  value       = module.management.resource_group_name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the central Log Analytics workspace."
  value       = module.management.log_analytics_workspace_id
}

output "log_analytics_workspace_name" {
  description = "Name of the central Log Analytics workspace."
  value       = module.management.log_analytics_workspace_name
}

output "vm_data_collection_rule_id" {
  description = "Resource ID of the data collection rule for VMs."
  value       = module.management.vm_data_collection_rule_id
}

output "ama_identity_id" {
  description = "Resource ID of the user-assigned identity for the Azure Monitor Agent."
  value       = module.management.ama_identity_id
}
