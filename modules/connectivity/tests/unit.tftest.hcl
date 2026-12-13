# Offline tests: mocked providers, no Azure sign-in, no cost. They plan the
# module and check what spokes and governance depend on: the hub names, the
# Application Gateway subnet and rule order, and the input validation.
# Run from modules/connectivity: terraform init, then terraform test.

mock_provider "azurerm" {}

mock_provider "azapi" {
  # The hub module lists the Azure regions to find zones and region names.
  # One region, in the shape of the Azure API's locations response, is enough.
  mock_data "azapi_resource_action" {
    defaults = {
      output = {
        value = [
          {
            name        = "polandcentral"
            displayName = "Poland Central"
            metadata = {
              geography      = "Poland"
              geographyGroup = "Europe"
              regionCategory = "Recommended"
              regionType     = "Physical"
              pairedRegion   = []
            }
            availabilityZoneMappings = [
              { logicalZone = "1" },
              { logicalZone = "2" },
              { logicalZone = "3" },
            ]
          },
        ]
      }
    }
  }
}

# The AVM modules also use modtm, random, and time. They run offline as they
# are, and modtm sends nothing while enable_telemetry is false.

variables {
  tenant_id     = "44444444-4444-4444-4444-444444444444"
  location      = "polandcentral"
  environment   = "prod"
  instance      = "001"
  owner         = "platform-team"
  address_space = "10.0.0.0/16"
}

run "names_that_spokes_look_up" {
  command = plan

  variables {
    enable_firewall = true
  }

  # Spokes find the hub network and the firewall by name, so the templates
  # must give the names from modules/naming once the module fills the instance.
  assert {
    condition     = replace(local.hub_naming_convention.virtual_network_name, "$${sequence}", "001") == "vnet-hub-prod-plc-001"
    error_message = "The hub network name changed. Spokes look it up by name."
  }

  assert {
    condition     = replace(local.hub_naming_convention.firewall_name, "$${sequence}", "001") == "afw-hub-prod-plc-001"
    error_message = "The firewall name changed. Spokes look it up by name."
  }

  assert {
    condition     = output.firewall_name == "afw-hub-prod-plc-001"
    error_message = "The firewall_name output must match the name the hub module gets."
  }

  assert {
    condition     = output.dns_resource_group_name == "rg-hub-dns-prod-plc-001"
    error_message = "The DNS resource group name changed. The governance layer points Deploy-Private-DNS-Zones at it."
  }
}

run "no_firewall_name_without_a_firewall" {
  command = plan

  assert {
    condition     = output.firewall_name == null
    error_message = "firewall_name must be null when enable_firewall is false."
  }
}

run "application_gateway_subnet_and_rule_order" {
  command = plan

  variables {
    enable_application_gateway = true
    application_gateway_sites = {
      zeta  = { backend_fqdn = "app-zeta-prod-plc-001.azurewebsites.net", host_names = ["zeta.contoso.com"] }
      alpha = { backend_fqdn = "app-alpha-prod-plc-001.azurewebsites.net", host_names = ["alpha.contoso.com"] }
      other = { backend_fqdn = "app-other-prod-plc-001.azurewebsites.net" }
    }
  }

  # The second /24 of the hub's /22. The hub module packs its own subnets into
  # the first one.
  assert {
    condition     = local.application_gateway_subnet_prefix == "10.0.1.0/24"
    error_message = "The Application Gateway subnet must be the second /24 of the hub's /22."
  }

  # Sites with host names come first, in name order. The catch-all site gets
  # the last priority, so it never hides a named site.
  assert {
    condition = (
      local.application_gateway_rule_priorities["alpha"] == 100 &&
      local.application_gateway_rule_priorities["zeta"] == 110 &&
      local.application_gateway_rule_priorities["other"] == 20000
    )
    error_message = "Named sites must get priorities from 100 in name order, and the catch-all site 20000."
  }

  assert {
    condition     = output.application_gateway_name == "agw-hub-prod-plc-001"
    error_message = "The Application Gateway name changed."
  }
}

run "tags" {
  command = plan

  assert {
    condition = (
      local.tags.managed_by == "terraform" &&
      local.tags.layer == "20-connectivity" &&
      local.tags.owner == "platform-team"
    )
    error_message = "Every resource needs managed_by, layer, and owner."
  }
}

run "rejects_point_to_site_without_a_vpn_gateway" {
  command = plan

  variables {
    enable_vpn_point_to_site = true
  }

  expect_failures = [var.enable_vpn_point_to_site]
}

run "rejects_a_gateway_without_sites" {
  command = plan

  variables {
    enable_application_gateway = true
  }

  expect_failures = [var.enable_application_gateway]
}

run "rejects_two_catch_all_sites" {
  command = plan

  variables {
    application_gateway_sites = {
      one = { backend_fqdn = "app-one-prod-plc-001.azurewebsites.net" }
      two = { backend_fqdn = "app-two-prod-plc-001.azurewebsites.net" }
    }
  }

  expect_failures = [var.application_gateway_sites]
}

run "rejects_an_address_space_smaller_than_a_22" {
  command = plan

  variables {
    address_space = "10.0.0.0/24"
  }

  expect_failures = [var.address_space]
}
