locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.

  # 30-governance looks these up by name, so modules/naming holds the one copy.
  resource_group_name          = module.naming.platform_names.management_resource_group
  log_analytics_workspace_name = module.naming.platform_names.log_analytics_workspace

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
