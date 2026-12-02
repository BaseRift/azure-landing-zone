module "naming" {
  source = "../../modules/naming"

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

# The Azure Monitor Agent on each VM signs in as this identity. The
# Deploy-VM-Monitoring policy in 30-governance attaches it to every VM, so one
# identity serves all landing zones instead of one per VM. See docs/adr/0014.
module "ama_identity" {
  source  = "Azure/avm-res-managedidentity-userassignedidentity/azurerm"
  version = "0.6.0"

  name                = local.ama_managed_identity_name
  resource_group_name = module.resource_group.name
  location            = var.location
  tags                = local.tags
  enable_telemetry    = var.enable_telemetry
}

# What every VM sends to the central workspace. The Deploy-VM-Monitoring policy
# associates this rule with each VM, so change the collection here, not per VM.
# No kind: one rule serves Windows and Linux. Each agent skips the sources
# for the other OS.
module "vm_data_collection_rule" {
  source  = "Azure/avm-res-insights-datacollectionrule/azurerm"
  version = "0.2.0"

  name             = local.vm_data_collection_rule_name
  parent_id        = module.resource_group.resource_id
  location         = var.location
  description      = "VM insights performance counters, Windows events, and Linux syslog for VMs in every landing zone."
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  data_sources = {
    # The counter set that VM insights charts in the portal.
    performance_counters = [
      {
        name                          = "vm-insights-perf"
        counter_specifiers            = ["\\VmInsights\\DetailedMetrics"]
        sampling_frequency_in_seconds = 60
        streams                       = ["Microsoft-InsightsMetrics"]
      }
    ]
    windows_event_logs = [
      {
        name           = "windows-events"
        streams        = ["Microsoft-Event"]
        x_path_queries = local.windows_event_x_path_queries
      }
    ]
    syslog = [
      {
        name           = "linux-syslog"
        streams        = ["Microsoft-Syslog"]
        facility_names = ["*"]
        log_levels     = local.syslog_log_levels
      }
    ]
  }

  destinations = {
    log_analytics = [
      {
        name                  = local.dcr_workspace_destination
        workspace_resource_id = module.log_analytics_workspace.resource_id
      }
    ]
  }

  data_flows = [
    {
      streams      = ["Microsoft-InsightsMetrics", "Microsoft-Event", "Microsoft-Syslog"]
      destinations = [local.dcr_workspace_destination]
    }
  ]
}
