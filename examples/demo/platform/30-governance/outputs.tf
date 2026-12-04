output "management_group_resource_ids" {
  description = "Resource IDs of the management groups, keyed by management group ID."
  value       = module.governance.management_group_resource_ids
}

output "policy_assignment_resource_ids" {
  description = "Resource IDs of the policy assignments, keyed by management group and assignment name."
  value       = module.governance.policy_assignment_resource_ids
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the Log Analytics workspace that policies send logs to."
  value       = module.governance.log_analytics_workspace_id
}

output "baserift_version" {
  description = "The BaseRift release of the modules this deployment uses."
  value       = module.governance.baserift_version
}
