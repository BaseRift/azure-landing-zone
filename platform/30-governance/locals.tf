locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared part, so every layer uses the same region codes. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  # 10-management creates these. main.tf looks the workspace up by name, so
  # keep the names in step with 10-management.
  management_resource_group_name = "rg-management-${local.name_suffix}"
  log_analytics_workspace_name   = "log-management-${local.name_suffix}"

  # 20-connectivity creates this. main.tf looks it up by name, so keep it in
  # step with that layer.
  private_dns_resource_group_name = "rg-hub-dns-${local.name_suffix}"

  # Defender for Cloud creates this resource group in each subscription to
  # hold its continuous export settings.
  mdfc_export_resource_group_name = "rg-mdfc-export-${local.name_suffix}"

  # Must match the IDs in lib/alz-lite.alz_architecture_definition.yaml.
  root_management_group_id         = "alz"
  management_management_group_id   = "alz-management"
  connectivity_management_group_id = "alz-connectivity"
}
