locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared part, so every layer uses the same region codes. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  # 30-governance looks these up by name. Keep them in step with
  # platform/30-governance/locals.tf.
  resource_group_name          = "rg-management-${local.name_suffix}"
  log_analytics_workspace_name = "log-management-${local.name_suffix}"

  # The workspace's own diagnostic setting points back to the workspace. The
  # module can't reference its own output, so build the ID from the name.
  log_analytics_workspace_id = provider::azapi::resource_group_resource_id(
    var.management_subscription_id,
    local.resource_group_name,
    "Microsoft.OperationalInsights/workspaces",
    [local.log_analytics_workspace_name],
  )

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "10-management"
    owner      = var.owner
  })
}
