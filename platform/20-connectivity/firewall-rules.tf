# A firewall policy with no rules denies everything, so turning on the firewall
# alone gives spokes no internet. These rules allow web traffic and Windows
# activation from every spoke in the region. See docs/adr/0010.
module "firewall_egress_rules" {
  source  = "Azure/avm-res-network-firewallpolicy/azurerm//modules/rule_collection_groups"
  version = "0.4.0"
  count   = var.enable_firewall ? 1 : 0

  enable_telemetry = var.enable_telemetry

  firewall_policy_rule_collection_group_firewall_policy_id = module.hub.firewall_policies[local.hub_key].id
  firewall_policy_rule_collection_group_name               = "rcg-egress"
  firewall_policy_rule_collection_group_priority           = 1000

  # Azure processes network rules before application rules.
  firewall_policy_rule_collection_group_network_rule_collection = [
    {
      action   = "Allow"
      name     = "allow-windows-activation"
      priority = 100
      rule = [
        {
          name        = "azkms"
          description = "Windows activation through azkms.core.windows.net. Basic has no DNS proxy, so the rule uses the IPs that Microsoft publishes."
          protocols   = ["TCP"]
          # https://learn.microsoft.com/troubleshoot/azure/virtual-machines/windows/custom-routes-enable-kms-activation
          source_addresses      = [var.address_space]
          destination_addresses = local.azure_kms_ip_addresses
          destination_ports     = ["1688"]
        },
      ]
    },
  ]

  # Any FQDN: the firewall logs every web flow but doesn't filter destinations
  # yet. Narrow target FQDNs here when a customer wants an allowlist.
  firewall_policy_rule_collection_group_application_rule_collection = [
    {
      action   = "Allow"
      name     = "allow-web"
      priority = 200
      rule = [
        {
          name              = "any-web"
          description       = "HTTP and HTTPS from every spoke to any destination."
          source_addresses  = [var.address_space]
          destination_fqdns = ["*"]
          protocols = [
            { type = "Http", port = 80 },
            { type = "Https", port = 443 },
          ]
        },
      ]
    },
  ]
}
