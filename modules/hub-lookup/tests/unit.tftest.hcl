# Offline tests: a mocked provider, no Azure sign-in, no cost. Each run fakes
# a hub with different features and checks what the module reports.
# Run from modules/hub-lookup: terraform init, then terraform test.

mock_provider "azapi" {}

variables {
  connectivity_subscription_id = "11111111-1111-1111-1111-111111111111"
  location                     = "polandcentral"
}

run "empty_hub" {
  command = plan

  override_data {
    target = data.azapi_resource_list.firewalls
    values = { output = { names = null } }
  }
  override_data {
    target = data.azapi_resource_list.gateways
    values = { output = { gateways = null } }
  }
  override_data {
    target = data.azapi_resource_list.dns_resolvers
    values = { output = { names = null } }
  }

  assert {
    condition     = output.resource_group_name == "rg-hub-prod-plc-001"
    error_message = "The hub resource group name must come from modules/naming."
  }
  assert {
    condition     = !output.has_firewall && !output.has_gateway && !output.has_dns_resolver
    error_message = "An empty hub must report no features."
  }
  assert {
    condition     = output.vpn_client_address_pool == null
    error_message = "An empty hub must report no VPN client pool."
  }
}

run "firewall_and_resolver_only" {
  command = plan

  override_data {
    target = data.azapi_resource_list.firewalls
    values = { output = { names = ["afw-hub-prod-plc-001"] } }
  }
  override_data {
    target = data.azapi_resource_list.gateways
    values = { output = { gateways = [] } }
  }
  override_data {
    target = data.azapi_resource_list.dns_resolvers
    values = { output = { names = ["dnspr-hub-prod-plc-001"] } }
  }

  assert {
    condition     = output.has_firewall && output.has_dns_resolver
    error_message = "The module must find the hub's firewall and resolver by name."
  }
  assert {
    condition     = !output.has_gateway && output.vpn_client_address_pool == null
    error_message = "A hub without a gateway must report no gateway and no VPN client pool."
  }
}

run "ignores_resources_with_other_names" {
  command = plan

  variables {
    hub = { instance = "002" }
  }

  override_data {
    target = data.azapi_resource_list.firewalls
    values = { output = { names = ["afw-hub-prod-plc-001"] } }
  }
  override_data {
    target = data.azapi_resource_list.gateways
    values = { output = { gateways = [] } }
  }
  override_data {
    target = data.azapi_resource_list.dns_resolvers
    values = { output = { names = ["dnspr-hub-prod-plc-001"] } }
  }

  assert {
    condition     = !output.has_firewall && !output.has_dns_resolver
    error_message = "The module must match the firewall and resolver by the hub's own names."
  }
}

run "vpn_gateway_with_point_to_site" {
  command = plan

  override_data {
    target = data.azapi_resource_list.firewalls
    values = { output = { names = [] } }
  }
  override_data {
    target = data.azapi_resource_list.gateways
    values = {
      output = {
        gateways = [
          { name = "vgw-vpn-hub-prod-plc-001", type = "Vpn", vpn_client_address_pools = ["172.16.200.0/24"] },
        ]
      }
    }
  }
  override_data {
    target = data.azapi_resource_list.dns_resolvers
    values = { output = { names = [] } }
  }

  assert {
    condition     = output.has_gateway
    error_message = "The module must find the VPN gateway."
  }
  assert {
    condition     = output.vpn_client_address_pool == "172.16.200.0/24"
    error_message = "The module must read the VPN client pool from the gateway."
  }
}

run "expressroute_gateway_has_no_vpn_pool" {
  command = plan

  override_data {
    target = data.azapi_resource_list.firewalls
    values = { output = { names = [] } }
  }
  override_data {
    target = data.azapi_resource_list.gateways
    values = {
      output = {
        gateways = [
          { name = "ergw-hub-prod-plc-001", type = "ExpressRoute", vpn_client_address_pools = null },
        ]
      }
    }
  }
  override_data {
    target = data.azapi_resource_list.dns_resolvers
    values = { output = { names = [] } }
  }

  assert {
    condition     = output.has_gateway && output.vpn_client_address_pool == null
    error_message = "An ExpressRoute gateway counts as a gateway, with no VPN client pool."
  }
}
