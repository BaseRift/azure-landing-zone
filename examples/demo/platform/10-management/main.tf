module "naming" {
  source = "../../../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.5.0"

  name             = local.resource_group_name
  location         = var.location
  tags             = local.tags
  enable_telemetry = var.enable_telemetry
}

module "log_analytics_workspace" {
  source  = "Azure/avm-res-operationalinsights-workspace/azurerm"
  version = "0.5.1"

  name                = local.log_analytics_workspace_name
  resource_group_name = module.resource_group.name
  location            = var.location
  tags                = local.tags
  enable_telemetry    = var.enable_telemetry

  log_analytics_workspace_sku               = "PerGB2018"
  log_analytics_workspace_retention_in_days = var.log_retention_in_days
  log_analytics_workspace_daily_quota_gb    = var.log_daily_quota_gb

  # Shared keys off: agents and diagnostic settings sign in with
  # Microsoft Entra ID instead.
  log_analytics_workspace_local_authentication_enabled = false

  # The module turns these off by default, which only works with an Azure
  # Monitor Private Link Scope. Without one, you couldn't query in the portal.
  # Microsoft Entra ID and Azure RBAC still protect access.
  log_analytics_workspace_internet_ingestion_enabled = "true"
  log_analytics_workspace_internet_query_enabled     = "true"

  # Lets people read logs for resources they can access, without access to
  # the whole workspace.
  log_analytics_workspace_allow_resource_only_permissions = true

  # The workspace's own audit logs, such as who ran which query. This also
  # matches what the Deploy-Diag-LogsCat policy in 30-governance expects.
  diagnostic_settings = {
    self = {
      name                  = "diag-${local.log_analytics_workspace_name}"
      log_groups            = ["allLogs"]
      metric_categories     = []
      workspace_resource_id = local.log_analytics_workspace_id
    }
  }
}
