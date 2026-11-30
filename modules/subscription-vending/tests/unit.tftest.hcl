# Offline tests: mocked providers, no Azure sign-in, no cost. They plan the
# module with a fake hub and check what every spoke depends on.
# Run from modules/subscription-vending: terraform init, then terraform test.

mock_provider "azapi" {}
mock_provider "modtm" {}
mock_provider "random" {}

override_data {
  target = data.azapi_resource.hub_virtual_network
  values = {
    id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-hub-prod-plc-001/providers/Microsoft.Network/virtualNetworks/vnet-hub-prod-plc-001"
  }
}

override_data {
  target = data.azapi_resource.hub_firewall
  values = {
    output = { private_ip_address = "10.0.0.4" }
  }
}

override_data {
  target = data.azapi_resource_list.hub_dns_zones
  values = {
    output = {
      names = [
        "privatelink.blob.core.windows.net",
        "privatelink.vaultcore.azure.net",
        "polandcentral.azure.local",
      ]
    }
  }
}

override_data {
  target = data.azapi_resource.hub_dns_resolver_inbound
  values = {
    output = { ip_configurations = [{ privateIpAddress = "10.0.1.4" }] }
  }
}

override_data {
  target = data.azapi_resource.vm_dns_zone
  values = {
    id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-hub-dns-prod-plc-001/providers/Microsoft.Network/privateDnsZones/polandcentral.azure.local"
  }
}

variables {
  workload_subscription_id     = "22222222-2222-2222-2222-222222222222"
  connectivity_subscription_id = "11111111-1111-1111-1111-111111111111"
  workload                     = "corp-example"
  location                     = "polandcentral"
  environment                  = "prod"
  instance                     = "001"
  owner                        = "platform-team"
  address_space                = "10.0.4.0/24"
}

run "defaults_match_corp_example" {
  command = plan

  assert {
    condition     = output.resource_group_name == "rg-corp-example-network-prod-plc-001"
    error_message = "The resource group name changed. workloads/ layers look it up by name."
  }

  assert {
    condition     = output.virtual_network_name == "vnet-corp-example-prod-plc-001"
    error_message = "The network name changed. workloads/ layers look it up by name."
  }

  assert {
    condition     = length(output.subnet_names) == 1 && output.subnet_names["app"] == "snet-corp-example-app-prod-plc-001"
    error_message = "The default subnet must be app, named snet-<workload>-app-<suffix>."
  }

  assert {
    condition     = length(output.subnet_address_prefixes) == 1 && output.subnet_address_prefixes["app"] == "10.0.4.0/26"
    error_message = "The app subnet must take the first /26."
  }

  assert {
    condition     = local.hub.resource_group_name == "rg-hub-prod-plc-001" && local.hub.virtual_network_name == "vnet-hub-prod-plc-001" && local.hub.firewall_name == "afw-hub-prod-plc-001" && local.hub.dns_resolver_name == "dnspr-hub-prod-plc-001" && local.hub.dns_resource_group_name == "rg-hub-dns-prod-plc-001" && local.hub.vm_dns_zone_name == "polandcentral.azure.local"
    error_message = "The derived hub names don't match the names 20-connectivity builds."
  }

  assert {
    condition     = output.hub_dns_zone_link_count == 2 && length(output.dns_servers) == 0
    error_message = "In links mode, the spoke links every hub zone except the VM zone, and keeps Azure's default DNS."
  }

  assert {
    condition     = length(azapi_resource.vm_dns_registration_link) == 1
    error_message = "The spoke needs the VM zone link."
  }

  assert {
    condition     = length(local.route_tables) == 0
    error_message = "No route table until the spoke opts in to the firewall."
  }
}

run "dev_spoke_finds_prod_hub" {
  command = plan

  variables {
    environment = "dev"
  }

  assert {
    condition     = output.virtual_network_name == "vnet-corp-example-dev-plc-001" && local.hub.virtual_network_name == "vnet-hub-prod-plc-001"
    error_message = "A dev spoke must keep looking for the prod hub."
  }
}

run "egress_through_firewall_with_vpn_return_route" {
  command = plan

  variables {
    route_internet_through_hub_firewall = true
    use_hub_gateway                     = true
    vpn_client_address_pool             = "172.16.200.0/24"
    subnets = {
      app  = { netnum = 0 }
      data = { netnum = 1 }
    }
  }

  assert {
    condition     = length(local.route_tables) == 2 && contains(keys(local.route_tables), "app") && contains(keys(local.route_tables), "data")
    error_message = "Each subnet needs its own route table."
  }

  assert {
    condition     = local.route_tables["app"].name == "rt-corp-example-app-prod-plc-001"
    error_message = "The route table name changed."
  }

  assert {
    condition     = local.route_tables["app"].routes["internet"].next_hop_in_ip_address == "10.0.0.4"
    error_message = "0.0.0.0/0 must go to the firewall's private IP."
  }

  assert {
    condition     = local.route_tables["app"].routes["vpn_clients"].address_prefix == "172.16.200.0/24" && local.route_tables["app"].routes["vpn_clients"].next_hop_type == "VirtualNetworkGateway"
    error_message = "Replies to VPN clients must go to the hub gateway, not the firewall."
  }

  assert {
    condition     = local.route_tables["app"].bgp_route_propagation_enabled == false
    error_message = "BGP route propagation must stay off, so gateway routes can't bypass the firewall."
  }

  assert {
    condition     = output.subnet_address_prefixes["app"] == "10.0.4.0/26" && output.subnet_address_prefixes["data"] == "10.0.4.64/26"
    error_message = "netnum 1 must take the second /26."
  }
}

run "resolver_mode" {
  command = plan

  variables {
    spoke_dns_mode = "resolver"
  }

  assert {
    condition     = length(output.dns_servers) == 1 && output.dns_servers[0] == "10.0.1.4" && output.hub_dns_zone_link_count == 0
    error_message = "In resolver mode, the spoke uses the resolver's inbound IP and links no privatelink zones."
  }

  assert {
    condition     = length(azapi_resource.vm_dns_registration_link) == 1
    error_message = "The VM registration link stays in resolver mode. The resolver can't register VMs."
  }
}

run "rejects_vpn_pool_without_gateway" {
  command = plan

  variables {
    vpn_client_address_pool = "172.16.200.0/24"
  }

  expect_failures = [var.vpn_client_address_pool]
}

run "rejects_overlapping_subnets" {
  command = plan

  variables {
    subnets = {
      app  = { netnum = 0 }
      data = { netnum = 0 }
    }
  }

  expect_failures = [var.subnets]
}
