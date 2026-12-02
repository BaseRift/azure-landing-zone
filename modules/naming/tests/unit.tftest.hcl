# Offline tests: the module has no resources or providers, so these run with
# no Azure sign-in. Layers look up each other's resources by these names, so a
# change here that breaks a lookup fails a test first.
# Run from modules/naming: terraform init, then terraform test.

variables {
  location    = "polandcentral"
  environment = "prod"
  instance    = "001"
}

run "platform_names" {
  command = plan

  assert {
    condition = output.platform_names == {
      management_resource_group = "rg-management-prod-plc-001"
      log_analytics_workspace   = "log-management-prod-plc-001"
      vm_data_collection_rule   = "dcr-vm-prod-plc-001"
      ama_managed_identity      = "id-ama-prod-plc-001"
      hub_resource_group        = "rg-hub-prod-plc-001"
      hub_dns_resource_group    = "rg-hub-dns-prod-plc-001"
      hub_virtual_network       = "vnet-hub-prod-plc-001"
      hub_firewall              = "afw-hub-prod-plc-001"
      hub_dns_resolver          = "dnspr-hub-prod-plc-001"
    }
    error_message = "A platform name changed. Every layer that looks the resource up must change with it."
  }

  assert {
    condition     = output.spoke_names == null
    error_message = "spoke_names must be null when landing_zone isn't set."
  }
}

# 20-connectivity swaps the instance for the hub module's $${sequence}, so the
# names must end with the instance.
run "hub_names_end_with_the_instance" {
  command = plan

  variables {
    instance = "002"
  }

  assert {
    condition = alltrue([
      for name in [output.platform_names.hub_virtual_network, output.platform_names.hub_firewall, output.platform_names.hub_dns_resolver] :
      endswith(name, "-002")
    ])
    error_message = "Hub names must end with the instance, so 20-connectivity can build its naming convention from them."
  }
}

run "spoke_names" {
  command = plan

  variables {
    landing_zone = "corp-example"
    subnet_keys  = ["app", "data"]
  }

  assert {
    condition     = output.spoke_names.virtual_network == "vnet-corp-example-prod-plc-001"
    error_message = "The spoke virtual network name changed."
  }

  assert {
    condition     = output.spoke_names.network_resource_group == "rg-corp-example-network-prod-plc-001"
    error_message = "The spoke resource group name changed."
  }

  assert {
    condition = output.spoke_names.subnets["app"] == {
      subnet                 = "snet-corp-example-app-prod-plc-001"
      network_security_group = "nsg-corp-example-app-prod-plc-001"
      route_table            = "rt-corp-example-app-prod-plc-001"
    }
    error_message = "A subnet, NSG, or route table name changed."
  }

  assert {
    condition     = keys(output.spoke_names.subnets) == ["app", "data"]
    error_message = "subnets must have one entry for each key in subnet_keys."
  }
}

run "dev_environment_and_another_region" {
  command = plan

  variables {
    environment = "dev"
    location    = "westeurope"
  }

  assert {
    condition     = output.name_suffix == "dev-weu-001"
    error_message = "name_suffix must be <env>-<region>-<instance>."
  }
}

run "rejects_an_unknown_region" {
  command = plan

  variables {
    location = "eastus2"
  }

  expect_failures = [var.location]
}

run "rejects_a_short_instance" {
  command = plan

  variables {
    instance = "1"
  }

  expect_failures = [var.instance]
}

run "rejects_an_uppercase_landing_zone" {
  command = plan

  variables {
    landing_zone = "Corp"
  }

  expect_failures = [var.landing_zone]
}

run "rejects_a_subnet_key_with_a_space" {
  command = plan

  variables {
    landing_zone = "corp-example"
    subnet_keys  = ["my app"]
  }

  expect_failures = [var.subnet_keys]
}
