module "naming" {
  source = "../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

data "azapi_client_config" "current" {}

# The workspace comes from 10-management. Looking it up makes the plan fail
# early, with a clear error, if that layer isn't deployed yet. A plain ID isn't
# enough: some policy role assignments are created on the workspace itself.
data "azapi_resource" "log_analytics_workspace" {
  type      = "Microsoft.OperationalInsights/workspaces@2023-09-01"
  name      = local.log_analytics_workspace_name
  parent_id = provider::azapi::subscription_resource_id(var.management_subscription_id, "Microsoft.Resources/resourceGroups", [local.management_resource_group_name])
}

# The private DNS zones come from 20-connectivity. Looking up their resource
# group makes the plan fail early if that layer isn't deployed yet. The
# Deploy-Private-DNS-Zones policy gets role assignments on each zone.
data "azapi_resource" "private_dns_resource_group" {
  type      = "Microsoft.Resources/resourceGroups@2024-03-01"
  name      = local.private_dns_resource_group_name
  parent_id = provider::azapi::tenant_resource_id("Microsoft.Resources/subscriptions", [var.connectivity_subscription_id])
}

module "alz" {
  source  = "Azure/avm-ptn-alz/azurerm"
  version = "0.22.0"

  architecture_name  = "alz-lite"
  parent_resource_id = data.azapi_client_config.current.tenant_id
  location           = var.location
  enable_telemetry   = var.enable_telemetry

  # Values that several library assignments share, keyed by the default names
  # in the library's alz_policy_default_values.json.
  policy_default_values = {
    log_analytics_workspace_id = jsonencode({ value = data.azapi_resource.log_analytics_workspace.id })
    email_security_contact     = jsonencode({ value = var.security_contact_email })
    resource_group_location    = jsonencode({ value = var.location })
    resource_group_name_mdfc   = jsonencode({ value = local.mdfc_export_resource_group_name })

    # Deploy-Private-DNS-Zones builds every zone ID from these three. Without
    # them, the IDs keep the library's placeholders.
    private_dns_zone_subscription_id     = jsonencode({ value = var.connectivity_subscription_id })
    private_dns_zone_resource_group_name = jsonencode({ value = data.azapi_resource.private_dns_resource_group.name })
    private_dns_zone_region              = jsonencode({ value = var.location })
  }

  policy_assignments_to_modify = {
    (local.root_management_group_id) = {
      policy_assignments = {
        Allowed-Locations = {
          parameters = {
            listOfAllowedLocations = jsonencode({ value = var.allowed_locations })
          }
        }
        # The library sets every paid Defender plan to Disabled except Defender
        # for AI Services, which defaults to DeployIfNotExists. A remediation task
        # would turn that paid plan on. See docs/policies.md.
        Deploy-MDFC-Config-H224 = {
          parameters = {
            enableAscForAI = jsonencode({ value = "Disabled" })
          }
        }
      }
    }
  }

  # This layer places every subscription, platform and landing zone, so one
  # state owns all placements and the policies apply before anything is built.
  # See docs/adr/0005 and docs/adr/0008.
  subscription_placement = local.subscription_placement
}
