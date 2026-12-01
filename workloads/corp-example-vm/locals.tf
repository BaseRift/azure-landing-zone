locals {
  # <type>-<workload>-<env>-<region>-<instance>. See docs/adr/0001.
  abbr        = module.naming.abbreviations
  name_suffix = module.naming.name_suffix

  resource_group_name = "${local.abbr.resource_group}-${var.workload}-${local.name_suffix}"
  vm_name             = "${local.abbr.virtual_machine}-${var.workload}-${local.name_suffix}"
  nic_name            = "${local.abbr.network_interface}-${var.workload}-${local.name_suffix}"
  os_disk_name        = "${local.abbr.os_disk}-${var.workload}-${local.name_suffix}"

  # Static Web Apps doesn't run in Poland Central, so the site's names use
  # the code of the site's own region.
  site_resource_group_name = "${local.abbr.resource_group}-${var.workload}-site-${module.site_naming.name_suffix}"
  static_web_app_name      = "${local.abbr.static_web_app}-${var.workload}-site-${module.site_naming.name_suffix}"

  # Redeploy the site only when something it publishes changes: site/, docs/,
  # the build script, or a page that site/nav.json lists or discovers. The
  # discover patterns are the same ones build-site.ps1 uses, so a new landing
  # zone's README triggers a deploy too.
  repo_root  = abspath("${path.module}/../..")
  site_nav   = jsondecode(file("${local.repo_root}/site/nav.json")).nav
  site_items = flatten([for group in local.site_nav : [for item in try(group.items, []) : item.source]])
  site_discovered = flatten([
    for group in local.site_nav : [for pattern in try(group.discover, []) : fileset(local.repo_root, pattern)]
  ])
  site_files = sort(distinct(concat(
    [for f in fileset(local.repo_root, "{site,docs}/**") : f if !startswith(f, "site/dist/")],
    ["scripts/build-site.ps1"],
    local.site_items,
    local.site_discovered,
  )))
  site_content_hash = sha1(join(",", [for f in local.site_files : "${f}:${filesha1("${local.repo_root}/${f}")}"]))

  nic_ip_configuration_name = "${local.abbr.ip_configuration}-${local.nic_name}"

  # landing-zones/corp-example creates these through modules/subscription-vending.
  # Keep them in step with that module's locals.tf.
  spoke_resource_group_name  = "${local.abbr.resource_group}-${var.landing_zone}-network-${local.name_suffix}"
  spoke_virtual_network_name = "${local.abbr.virtual_network}-${var.landing_zone}-${local.name_suffix}"
  spoke_app_subnet_name      = "${local.abbr.subnet}-${var.landing_zone}-app-${local.name_suffix}"

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "workloads/${var.workload}"
    owner      = var.owner
  })
}
