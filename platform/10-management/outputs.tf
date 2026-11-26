output "resource_group_name" {
  description = "Name of the management resource group."
  value       = module.resource_group.name
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the central Log Analytics workspace. 30-governance looks it up by name."
  value       = module.log_analytics_workspace.resource_id
}

output "log_analytics_workspace_name" {
  description = "Name of the central Log Analytics workspace."
  value       = local.log_analytics_workspace_name
}
