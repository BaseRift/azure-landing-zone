locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared part, so every layer uses the same region codes. See docs/adr/0001.
  name_suffix = module.naming.name_suffix

  # Spokes and 30-governance will look these up by name. Keep them stable.
  resource_group_name     = "rg-hub-${local.name_suffix}"
  dns_resource_group_name = "rg-hub-dns-${local.name_suffix}"

  # The hub module fills $${sequence} with the CAF instance count, starting at
  # var.instance. It counts up when it creates several resources of one type,
  # such as the two public IPs of an active-active VPN gateway. See docs/adr/0001.
  # CAF has no abbreviation for DDoS plans or DNS security policies, so those
  # are this project's choice.
  hub_name_prefix = "${var.environment}-${module.naming.region_code}"
  hub_naming_convention = {
    virtual_network_name                                        = "vnet-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_name                                               = "afw-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_policy_name                                        = "afwp-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_public_ip_name                                     = "pip-afw-hub-${local.hub_name_prefix}-$${sequence}"
    firewall_management_public_ip_name                          = "pip-afw-mgmt-hub-${local.hub_name_prefix}-$${sequence}"
    route_table_firewall_name                                   = "rt-afw-hub-${local.hub_name_prefix}-$${sequence}"
    route_table_user_subnets_name                               = "rt-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_name                  = "vgw-er-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_ip_configuration_name = "ipconfig-vgw-er-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_express_route_public_ip_name        = "pip-vgw-er-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_name                            = "vgw-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_ip_configuration_name           = "ipconfig-vgw-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_vpn_public_ip_name                  = "pip-vgw-vpn-hub-${local.hub_name_prefix}-$${sequence}"
    virtual_network_gateway_route_table_name                    = "rt-vgw-hub-${local.hub_name_prefix}-$${sequence}"
    private_dns_resolver_name                                   = "dnspr-hub-${local.hub_name_prefix}-$${sequence}"
    dns_resolver_policy_name                                    = "dnspol-hub-${local.hub_name_prefix}-$${sequence}"
    dns_resolver_domain_list_name                               = "dnsdl-hub-${local.hub_name_prefix}-$${sequence}"
    bastion_host_name                                           = "bas-hub-${local.hub_name_prefix}-$${sequence}"
    bastion_host_public_ip_name                                 = "pip-bas-hub-${local.hub_name_prefix}-$${sequence}"
    ddos_protection_plan_name                                   = "ddos-hub-${local.hub_name_prefix}-$${sequence}"
    nat_gateway_name                                            = "ng-hub-${local.hub_name_prefix}-$${sequence}"
  }

  # Map key for the one hub. The hub module keys its outputs by it.
  hub_key = "primary"

  # IPs of azkms.core.windows.net in the Azure global cloud. Windows activation
  # needs them in a network rule, because Basic can't resolve FQDNs there.
  azure_kms_ip_addresses = ["20.118.99.224", "40.83.235.53"]

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "20-connectivity"
    owner      = var.owner
  })
}
