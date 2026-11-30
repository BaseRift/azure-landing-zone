module "naming" {
  source = "../naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

module "hub_naming" {
  source = "../naming"

  location    = var.location
  environment = var.hub.environment
  instance    = var.hub.instance
}

# Looking up the hub makes the plan fail early, with a clear error, if
# 20-connectivity isn't deployed yet.
data "azapi_resource" "hub_virtual_network" {
  type      = "Microsoft.Network/virtualNetworks@2024-05-01"
  name      = local.hub.virtual_network_name
  parent_id = provider::azapi::subscription_resource_id(var.connectivity_subscription_id, "Microsoft.Resources/resourceGroups", [local.hub.resource_group_name])
}

# The firewall's private IP is the spoke's next hop to the internet. Looking it
# up by name, like the hub network, keeps landing zones free of the hub's state.
data "azapi_resource" "hub_firewall" {
  count = var.route_internet_through_hub_firewall ? 1 : 0

  type      = "Microsoft.Network/azureFirewalls@2024-05-01"
  name      = local.hub.firewall_name
  parent_id = provider::azapi::subscription_resource_id(var.connectivity_subscription_id, "Microsoft.Resources/resourceGroups", [local.hub.resource_group_name])
  response_export_values = {
    private_ip_address = "properties.ipConfigurations[0].properties.privateIPAddress"
  }
}

# Spoke DNS has two modes. See docs/adr/0009.
# - links: link the spoke to every hub zone. Free, but only Azure resources can
#   use it.
# - resolver: point the spoke at the hub's DNS Private Resolver. Needed once VPN
#   users or offices must resolve private endpoints.

# Links connect a network to a zone, not a resource. Private endpoint records
# come from the Deploy-Private-DNS-Zones policy, so new resources need nothing.
data "azapi_resource_list" "hub_dns_zones" {
  count = var.spoke_dns_mode == "links" ? 1 : 0

  type = "Microsoft.Network/privateDnsZones@2024-06-01"
  parent_id = provider::azapi::subscription_resource_id(
    var.connectivity_subscription_id,
    "Microsoft.Resources/resourceGroups",
    [local.hub.dns_resource_group_name],
  )
  response_export_values = {
    names = "value[].name"
  }
}

resource "azapi_resource" "hub_dns_zone_links" {
  for_each = local.hub_dns_zone_ids

  type      = "Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01"
  name      = local.dns_link_name
  parent_id = each.value
  location  = "global"
  tags      = local.tags

  body = {
    properties = {
      registrationEnabled = false
      virtualNetwork = {
        id = module.landing_zone.virtual_network_resource_ids[local.vnet_key]
      }
    }
  }
}

# 20-connectivity creates the default inbound endpoint with a fixed name and a
# static IP.
data "azapi_resource" "hub_dns_resolver_inbound" {
  count = var.spoke_dns_mode == "resolver" ? 1 : 0

  type = "Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01"
  name = "dns"
  parent_id = provider::azapi::resource_group_resource_id(
    var.connectivity_subscription_id,
    local.hub.resource_group_name,
    "Microsoft.Network/dnsResolvers",
    [local.hub.dns_resolver_name],
  )
  response_export_values = {
    ip_configurations = "properties.ipConfigurations"
  }
}

# The hub's autoregistration zone. A link with registration on is the only way
# for VMs in this spoke to get DNS names: the resolver answers lookups, but it
# doesn't register anything. In links mode, the spoke also needs this link to
# resolve VM names, even with registration off.
data "azapi_resource" "vm_dns_zone" {
  count = local.vm_dns_link_enabled ? 1 : 0

  type = "Microsoft.Network/privateDnsZones@2024-06-01"
  name = local.hub.vm_dns_zone_name
  parent_id = provider::azapi::subscription_resource_id(
    var.connectivity_subscription_id,
    "Microsoft.Resources/resourceGroups",
    [local.hub.dns_resource_group_name],
  )
}

# Created in the hub's DNS resource group, in the connectivity subscription,
# like the hub side of the peering. Links have no charge.
resource "azapi_resource" "vm_dns_registration_link" {
  count = local.vm_dns_link_enabled ? 1 : 0

  type      = "Microsoft.Network/privateDnsZones/virtualNetworkLinks@2024-06-01"
  name      = local.dns_link_name
  parent_id = data.azapi_resource.vm_dns_zone[0].id
  location  = "global"
  tags      = local.tags

  body = {
    properties = {
      registrationEnabled = var.enable_vm_dns_registration
      virtualNetwork = {
        id = module.landing_zone.virtual_network_resource_ids[local.vnet_key]
      }
    }
  }
}

# The AVM subscription vending module, used on an existing subscription.
# 30-governance places the subscription, so this module doesn't. See
# docs/adr/0008. Every feature flag is set here, so a module upgrade can't turn
# one on.
module "landing_zone" {
  source  = "Azure/avm-ptn-alz-sub-vending/azure"
  version = "0.3.4"

  location         = var.location
  enable_telemetry = var.enable_telemetry

  subscription_id                                   = var.workload_subscription_id
  subscription_alias_enabled                        = false
  subscription_update_existing                      = false
  subscription_management_group_association_enabled = false

  # Workloads need Compute, with encryption at host. DevTestLab holds shutdown
  # schedules, in the regions that offer them. Policies need insights and
  # Security to deploy diagnostic settings and Defender settings. The azapi
  # provider registers Network on its own, because the module registers
  # providers only after the network exists.
  subscription_register_resource_providers_enabled = true
  subscription_register_resource_providers_and_features = {
    "Microsoft.Compute"    = ["EncryptionAtHost"]
    "Microsoft.DevTestLab" = []
    "Microsoft.Network"    = []
    "microsoft.insights"   = []
    "Microsoft.Security"   = []
  }

  resource_group_creation_enabled = true
  resource_groups = {
    (local.rg_key) = {
      name = local.resource_group_name
      tags = local.tags
    }
    # Azure creates this group for Network Watcher with the first network in a
    # region. The module recommends managing it, so it has tags and an owner.
    network_watcher = {
      name = "NetworkWatcherRG"
      tags = local.tags
    }
  }

  # No custom rules. The default rules allow traffic from peered networks and
  # deny traffic from the internet, which is what a corp workload needs. The
  # Deny-Subnet-Without-Nsg policy requires one on every subnet.
  network_security_group_enabled = true
  network_security_groups = {
    for key, subnet in local.subnets : key => {
      name               = subnet.network_security_group_name
      resource_group_key = local.rg_key
      tags               = local.tags
    }
  }

  virtual_network_enabled = true
  virtual_networks = {
    (local.vnet_key) = {
      name               = local.virtual_network_name
      address_space      = [var.address_space]
      resource_group_key = local.rg_key
      tags               = local.tags
      dns_servers        = local.dns_servers

      subnets = {
        for key, subnet in local.subnets : key => {
          name           = subnet.name
          address_prefix = subnet.address_prefix
          network_security_group = {
            key_reference = key
          }
          # Internet access only through the hub firewall, and only when
          # the spoke opts in. See docs/adr/0010.
          default_outbound_access_enabled = false
          route_table = var.route_internet_through_hub_firewall ? {
            key_reference = key
          } : null
        }
      }

      hub_peering_enabled      = true
      hub_network_resource_id  = data.azapi_resource.hub_virtual_network.id
      hub_peering_direction    = "both"
      hub_peering_name_tohub   = local.peering_to_hub_name
      hub_peering_name_fromhub = local.peering_from_hub_name
      # The module defaults both gateway settings to true. Azure rejects them
      # while the hub has no gateway.
      hub_peering_options_tohub = {
        use_remote_gateways = var.use_hub_gateway
      }
      hub_peering_options_fromhub = {
        allow_gateway_transit = var.use_hub_gateway
      }

      mesh_peering_enabled    = false
      vwan_connection_enabled = false
      ddos_protection_enabled = false
    }
  }

  route_table_enabled = var.route_internet_through_hub_firewall
  route_tables        = local.route_tables

  role_assignment_enabled = false
  umi_enabled             = false
  # Budgets come later, behind a flag. See docs/roadmap.md.
  budget_enabled = false
}
