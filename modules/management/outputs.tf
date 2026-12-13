output "resource_group_name" {
  description = "Name of the management resource group."
  value       = module.resource_group.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the central Log Analytics workspace. The governance layer looks it up by name."
  value       = module.log_analytics_workspace.resource_id
}

output "log_analytics_workspace_name" {
  description = "Name of the central Log Analytics workspace."
  value       = local.log_analytics_workspace_name
}

output "vm_data_collection_rule_id" {
  description = "Resource ID of the data collection rule for VMs. The governance layer looks it up by name."
  value       = module.vm_data_collection_rule.resource_id
}

output "ama_identity_id" {
  description = "Resource ID of the user-assigned identity for the Azure Monitor Agent. The governance layer and workloads look it up by name."
  value       = module.ama_identity.resource_id
}

output "vm_data_collection_rule_name" {
  description = "Name of the data collection rule for VMs."
  value       = local.vm_data_collection_rule_name
}

output "ama_identity_name" {
  description = "Name of the user-assigned identity for the Azure Monitor Agent."
  value       = local.ama_managed_identity_name
}
