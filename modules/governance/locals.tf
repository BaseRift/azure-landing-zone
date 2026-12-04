locals {
  # The release this code belongs to. A git source downloads the whole
  # repository, so ../../VERSION exists in every copy of the module.
  baserift_version = trimspace(file("${path.module}/../../VERSION"))

  # azapi finds a resource by the full ID of its parent. Build each scope that
  # an earlier layer created once, so the lookups read by name.
  management_resource_group_id          = provider::azapi::subscription_resource_id(var.management_subscription_id, "Microsoft.Resources/resourceGroups", [local.management_resource_group_name])
  connectivity_subscription_resource_id = provider::azapi::tenant_resource_id("Microsoft.Resources/subscriptions", [var.connectivity_subscription_id])

  # Built-in role IDs are the same in every tenant. Name them here, so the code
  # that uses them reads as the role. See
  # https://learn.microsoft.com/azure/role-based-access-control/built-in-roles
  role_definition_ids = {
    managed_identity_operator = "f1a07417-d97a-45cb-824c-7a7467783830"
  }

  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared part, so every layer uses the same region codes. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  # 10-management and 20-connectivity create these, and main.tf looks them up
  # by name. modules/naming holds the one copy for every layer.
  management_resource_group_name  = module.naming.platform_names.management_resource_group
  log_analytics_workspace_name    = module.naming.platform_names.log_analytics_workspace
  private_dns_resource_group_name = module.naming.platform_names.hub_dns_resource_group
  vm_data_collection_rule_name    = module.naming.platform_names.vm_data_collection_rule
  ama_managed_identity_name       = module.naming.platform_names.ama_managed_identity

  # Defender for Cloud creates this resource group in each subscription to
  # hold its continuous export settings.
  mdfc_export_resource_group_name = "${module.naming.abbreviations.resource_group}-mdfc-export-${local.name_suffix}"

  # Must match the IDs in lib/alz-lite.alz_architecture_definition.yaml.
  root_management_group_id         = "alz"
  management_management_group_id   = "alz-management"
  connectivity_management_group_id = "alz-connectivity"

  # Full ALZ assigns the VM monitoring policies at these two groups, so VMs in
  # any landing zone or platform subscription get the agent. alz-sandbox doesn't.
  vm_monitoring_management_group_ids = ["alz-landingzones", "alz-platform"]
  vm_monitoring_policy_assignments   = ["Deploy-VM-Monitoring", "Deploy-VMSS-Monitoring"]

  # avm-ptn-alz keys each policy assignment by management group and name,
  # for example, alz-platform/Deploy-VM-Monitoring.
  vm_monitoring_assignment_keys = var.enable_vm_monitoring ? toset([
    for pair in setproduct(local.vm_monitoring_management_group_ids, local.vm_monitoring_policy_assignments) : "${pair[0]}/${pair[1]}"
  ]) : toset([])

  # Groups a landing zone subscription can go in, keyed by the short name that
  # var.landing_zone_subscriptions uses.
  landing_zone_management_group_ids = {
    corp    = "alz-corp"
    online  = "alz-online"
    sandbox = "alz-sandbox"
  }

  # Every subscription this layer places. Keys must stay stable: changing one
  # makes Terraform remove the old placement and create a new one.
  subscription_placement = merge(
    {
      management = {
        subscription_id       = var.management_subscription_id
        management_group_name = local.management_management_group_id
      }
      connectivity = {
        subscription_id       = var.connectivity_subscription_id
        management_group_name = local.connectivity_management_group_id
      }
    },
    {
      for key, lz in var.landing_zone_subscriptions : "lz-${key}" => {
        subscription_id       = lz.subscription_id
        management_group_name = local.landing_zone_management_group_ids[lz.management_group]
      }
    },
  )
}
