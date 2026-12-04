locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.

  # 30-governance looks these up by name, so modules/naming holds the one copy.
  resource_group_name          = module.naming.platform_names.management_resource_group
  log_analytics_workspace_name = module.naming.platform_names.log_analytics_workspace
  vm_data_collection_rule_name = module.naming.platform_names.vm_data_collection_rule
  ama_managed_identity_name    = module.naming.platform_names.ama_managed_identity

  # The workspace's own diagnostic setting points back to the workspace. The
  # module can't reference its own output, so build the ID from the name.
  log_analytics_workspace_id = provider::azapi::resource_group_resource_id(
    var.management_subscription_id,
    local.resource_group_name,
    "Microsoft.OperationalInsights/workspaces",
    [local.log_analytics_workspace_name],
  )

  dcr_workspace_destination = "central-workspace"

  # Warnings and errors, not every informational event, to keep ingestion
  # cost low. Security audit failures include failed sign-ins (event 4625).
  # The keyword is the Audit Failure bit, 0x10000000000000.
  windows_event_x_path_queries = [
    "Application!*[System[(Level=1 or Level=2 or Level=3)]]",
    "System!*[System[(Level=1 or Level=2 or Level=3)]]",
    "Security!*[System[(band(Keywords,4503599627370496))]]",
  ]

  # Warning and more severe, the same bar as the Windows events.
  syslog_log_levels = ["Warning", "Error", "Critical", "Alert", "Emergency"]

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "10-management"
    owner      = var.owner
  })
}
