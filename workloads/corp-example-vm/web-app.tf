# Test web app, published by Application Gateway in 20-connectivity. It's
# reachable only through its private endpoint, because Deny-Public-Endpoints on alz-corp
# rejects public network access. See README.md.
module "app_service_plan" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "2.1.0"
  count   = var.enable_web_app ? 1 : 0

  name             = local.app_service_plan_name
  location         = var.location
  parent_id        = module.resource_group.resource_id
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  os_type  = "Linux"
  sku_name = var.web_app_sku_name

  # The module defaults to three workers with zone balancing, which triples the
  # cost, and Basic plans don't support zone balancing.
  worker_count           = 1
  zone_balancing_enabled = false
}

# No diagnostic settings here: Deploy-Diag-AppService in 30-governance sends
# the app's logs to the central workspace. See docs/adr/0016.
module "web_app" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"
  count   = var.enable_web_app ? 1 : 0

  name                     = local.web_app_name
  location                 = var.location
  parent_id                = module.resource_group.resource_id
  service_plan_resource_id = module.app_service_plan[0].resource_id
  tags                     = local.tags
  enable_telemetry         = var.enable_telemetry

  kind    = "webapp"
  os_type = "Linux"

  public_network_access_enabled = false
  https_only                    = true

  # Deployments sign in with Microsoft Entra ID, not shared credentials.
  ftp_publish_basic_authentication_enabled = false
  scm_publish_basic_authentication_enabled = false

  # No code is deployed, so the runtime serves App Service's default page.
  site_config = {
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    application_stack = {
      node = {
        node_version = "24-lts"
      }
    }
  }

  # Deploy-Private-DNS-Zones on alz-corp registers the endpoint in the hub's
  # privatelink.azurewebsites.net zone, so Terraform doesn't manage the zone group.
  private_endpoints_manage_dns_zone_group = false
  private_endpoints = {
    sites = {
      name                   = local.web_private_endpoint_name
      network_interface_name = local.web_private_endpoint_nic
      subnet_resource_id     = data.azapi_resource.app_subnet.id
      # The module's default, written out: the app itself, not a slot.
      subresource_name = "sites"
      tags             = local.tags
    }
  }
}
