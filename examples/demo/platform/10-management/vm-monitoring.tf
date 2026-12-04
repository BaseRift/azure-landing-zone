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
