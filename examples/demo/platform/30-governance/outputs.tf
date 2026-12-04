output "management_group_resource_ids" {
  description = "Resource IDs of the management groups, keyed by management group ID."
  value       = module.alz.management_group_resource_ids
}

output "policy_assignment_resource_ids" {
  description = "Resource IDs of the policy assignments, keyed by management group and assignment name."
  value       = module.alz.policy_assignment_resource_ids
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace that policies send logs to. It comes from 10-management."
  value       = data.azapi_resource.log_analytics_workspace.id
}
