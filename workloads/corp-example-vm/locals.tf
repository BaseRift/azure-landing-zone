locals {
  # <type>-<workload>-<env>-<region>-<instance>. See docs/adr/0001.
  abbr        = module.naming.abbreviations
  name_suffix = module.naming.name_suffix

  resource_group_name = "${local.abbr.resource_group}-${var.workload}-${local.name_suffix}"
  vm_name             = "${local.abbr.virtual_machine}-${var.workload}-${local.name_suffix}"
  nic_name            = "${local.abbr.network_interface}-${var.workload}-${local.name_suffix}"
  os_disk_name        = "${local.abbr.os_disk}-${var.workload}-${local.name_suffix}"

  nic_ip_configuration_name = "${local.abbr.ip_configuration}-${local.nic_name}"

  # The test web app. Its name is also its host name, so its workload part
  # names the web app, not the layer. See README.md.
  web_workload              = "${var.landing_zone}-web"
  app_service_plan_name     = "${local.abbr.app_service_plan}-${local.web_workload}-${local.name_suffix}"
  web_app_name              = "${local.abbr.web_app}-${local.web_workload}-${local.name_suffix}"
  web_private_endpoint_name = "${local.abbr.private_endpoint}-${local.web_app_name}"
  web_private_endpoint_nic  = "${local.abbr.network_interface}-${local.web_private_endpoint_name}"

  # landing-zones/corp-example creates these through modules/subscription-vending.
  # Keep them in step with that module's locals.tf.
  spoke_resource_group_name  = "${local.abbr.resource_group}-${var.landing_zone}-network-${local.name_suffix}"
  spoke_virtual_network_name = "${local.abbr.virtual_network}-${var.landing_zone}-${local.name_suffix}"
  spoke_app_subnet_name      = "${local.abbr.subnet}-${var.landing_zone}-app-${local.name_suffix}"

  # 10-management creates it. See docs/adr/0014.
  ama_managed_identity_name      = module.naming.platform_names.ama_managed_identity
  management_resource_group_name = module.naming.platform_names.management_resource_group

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "workloads/${var.workload}"
    owner      = var.owner
  })
}
