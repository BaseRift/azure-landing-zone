module "connectivity" {
  source = "../../../../modules/connectivity"

  tenant_id = var.tenant_id

  owner                            = var.owner
  location                         = var.location
  environment                      = var.environment
  instance                         = var.instance
  tags                             = var.tags
  address_space                    = var.address_space
  enable_private_dns_zones         = var.enable_private_dns_zones
  enable_firewall                  = var.enable_firewall
  firewall_sku_tier                = var.firewall_sku_tier
  enable_bastion                   = var.enable_bastion
  bastion_sku                      = var.bastion_sku
  enable_vpn_gateway               = var.enable_vpn_gateway
  enable_vpn_point_to_site         = var.enable_vpn_point_to_site
  vpn_client_address_pool          = var.vpn_client_address_pool
  enable_expressroute_gateway      = var.enable_expressroute_gateway
  enable_ddos_protection           = var.enable_ddos_protection
  enable_private_dns_resolver      = var.enable_private_dns_resolver
  enable_application_gateway       = var.enable_application_gateway
  application_gateway_sku          = var.application_gateway_sku
  application_gateway_max_capacity = var.application_gateway_max_capacity
  enable_telemetry                 = var.enable_telemetry
  application_gateway_sites        = var.application_gateway_sites
}
