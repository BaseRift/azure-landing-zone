locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.
  abbr = module.naming.abbreviations

  # Spokes and 30-governance look these up by name, so modules/naming holds the
  # one copy.
  resource_group_name     = module.naming.platform_names.hub_resource_group
  dns_resource_group_name = module.naming.platform_names.hub_dns_resource_group

  # The hub module fills $${sequence} with the CAF instance count, starting at
  # var.instance. It counts up when it creates several resources of one type,
  # such as the IP configurations of a VPN gateway. See docs/adr/0001.
  # Names of child resources start with the parent's type, for example,
  # pip-afw-hub for the firewall's public IP.
  hub_name_prefix = module.naming.name_suffix_without_instance

  # Spokes look these three up by name, so their templates come from the names
  # in modules/naming, with the instance swapped for $${sequence}.
  hub_names = module.naming.platform_names
  hub_naming_convention = {
    virtual_network_name                                        = "${trimsuffix(local.hub_names.hub_virtual_network, var.instance)}$${sequence}"
    firewall_name                                               = "${trimsuffix(local.hub_names.hub_firewall, var.instance)}$${sequence}"
    firewall_policy_name                                        = "${local.abbr.firewall_policy}-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_public_ip_name                                     = "${local.abbr.public_ip}-${local.abbr.firewall}-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_management_public_ip_name                          = "${local.abbr.public_ip}-${local.abbr.firewall}-mgmt-hub-${local.hub_name_prefix}-$${sequence}"
    route_table_firewall_name                                   = "${local.abbr.route_table}-${local.abbr.firewall}-hub-${local.hub_name_prefix}-$${sequence}"
    route_table_user_subnets_name                               = "${local.abbr.route_table}-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_name                  = "${local.abbr.express_route_gateway}-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_ip_configuration_name = "${local.abbr.ip_configuration}-${local.abbr.express_route_gateway}-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_public_ip_name        = "${local.abbr.public_ip}-${local.abbr.express_route_gateway}-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_name                            = "${local.abbr.virtual_network_gateway}-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_ip_configuration_name           = "${local.abbr.ip_configuration}-${local.abbr.virtual_network_gateway}-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_public_ip_name                  = "${local.abbr.public_ip}-${local.abbr.virtual_network_gateway}-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_route_table_name                    = "${local.abbr.route_table}-${local.abbr.virtual_network_gateway}-hub-${local.hub_name_prefix}-$${sequence}"
    private_dns_resolver_name                                   = "${trimsuffix(local.hub_names.hub_dns_resolver, var.instance)}$${sequence}"
    dns_resolver_policy_name                                    = "${local.abbr.dns_security_policy}-hub-${local.hub_name_prefix}-$${sequence}"
    dns_resolver_domain_list_name                               = "${local.abbr.dns_domain_list}-hub-${local.hub_name_prefix}-$${sequence}"
    bastion_host_name                                           = "${local.abbr.bastion}-hub-${local.hub_name_prefix}-$${sequence}"
    bastion_host_public_ip_name                                 = "${local.abbr.public_ip}-${local.abbr.bastion}-hub-${local.hub_name_prefix}-$${sequence}"
    ddos_protection_plan_name                                   = "${local.abbr.ddos_protection_plan}-hub-${local.hub_name_prefix}-$${sequence}"
    nat_gateway_name                                            = "${local.abbr.nat_gateway}-hub-${local.hub_name_prefix}-$${sequence}"
  }

  # Map key for the one hub. The hub module keys its outputs by it.
  hub_key = "primary"

  # Application Gateway. The hub module doesn't create one, so this layer
  # names it with the same pattern as the firewall. See docs/adr/0018.
  application_gateway_name        = "${local.abbr.application_gateway}-hub-${module.naming.name_suffix}"
  application_gateway_public_ip   = "${local.abbr.public_ip}-${local.abbr.application_gateway}-hub-${module.naming.name_suffix}"
  application_gateway_subnet_name = "${local.abbr.subnet}-${local.abbr.application_gateway}-hub-${module.naming.name_suffix}"
  application_gateway_nsg_name    = "${local.abbr.network_security_group}-${local.abbr.application_gateway}-hub-${module.naming.name_suffix}"
  application_gateway_waf_name    = "${local.abbr.waf_policy}-hub-${module.naming.name_suffix}"
  application_gateway_waf_enabled = var.application_gateway_sku == "WAF_v2"

  # The hub module takes the first /22 of the region's range and packs its own
  # subnets into the first /24 of it. The gateway gets the second /24, the size
  # the Application Gateway docs ask for on v2, so it can scale to 125 instances.
  # https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure
  hub_address_prefix                 = cidrsubnet(var.address_space, 22 - tonumber(split("/", var.address_space)[1]), 0)
  application_gateway_subnet_prefix  = cidrsubnet(local.hub_address_prefix, 2, 1)
  application_gateway_hub_subnet_key = "application_gateway"

  # Rules with host names must come before the one catch-all site, so they get
  # the lower priorities. 20000 is the highest priority Azure allows.
  application_gateway_named_sites = sort([for key, site in var.application_gateway_sites : key if length(site.host_names) > 0])
  application_gateway_rule_priorities = {
    for key, site in var.application_gateway_sites : key => (
      length(site.host_names) > 0 ? 100 + 10 * index(local.application_gateway_named_sites, key) : 20000
    )
  }

  # IPs of azkms.core.windows.net in the Azure global cloud. Windows activation
  # needs them in a network rule, because Basic can't resolve FQDNs there.
  azure_kms_ip_addresses = ["20.118.99.224", "40.83.235.53"]

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "20-connectivity"
    owner      = var.owner
  })
}
