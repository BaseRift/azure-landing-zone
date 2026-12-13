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

output "baserift_version" {
  description = "The BaseRift release this module belongs to, from the VERSION file at the repository root."
  value       = local.baserift_version

  # The module source and the library URL each name the release, because a
  # module source must be a literal. Catch a root that bumps one and not the
  # other. See docs/adr/0019.
  precondition {
    condition     = var.library_ref == null || var.library_ref == "v${local.baserift_version}"
    error_message = "library_ref doesn't match this module's release. Set the ref in the alz provider's custom_url, and library_ref, to the same tag as the module source."
  }
}
