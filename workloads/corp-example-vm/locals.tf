locals {
  # <type>-<workload>-<env>-<region>-<instance>. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  resource_group_name = "rg-${var.workload}-${local.name_suffix}"
  vm_name             = "vm-${var.workload}-${local.name_suffix}"
  nic_name            = "nic-${var.workload}-${local.name_suffix}"
  os_disk_name        = "osdisk-${var.workload}-${local.name_suffix}"

  # landing-zones/corp-example creates these. Keep them in step with its locals.tf.
  spoke_resource_group_name  = "rg-${var.landing_zone}-network-${local.name_suffix}"
  spoke_virtual_network_name = "vnet-${var.landing_zone}-${local.name_suffix}"
  spoke_app_subnet_name      = "snet-${var.landing_zone}-app-${local.name_suffix}"

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "workloads/${var.workload}"
    owner      = var.owner
  })
}
