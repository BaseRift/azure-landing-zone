# Offline tests: mocked providers, no Azure sign-in, no cost. They plan the
# module and check what other layers depend on: the names they look up, and
# the workspace ID that the workspace's own diagnostic setting points to.
# Run from modules/management: terraform init, then terraform test.

mock_provider "azurerm" {}
mock_provider "azapi" {}

# The AVM modules also use modtm, random, and time. They run offline as they
# are, and modtm sends nothing while enable_telemetry is false.

variables {
  subscription_id = "33333333-3333-3333-3333-333333333333"
  location        = "polandcentral"
  environment     = "prod"
  instance        = "001"
  owner           = "platform-team"
}

run "names_that_other_layers_look_up" {
  command = plan

  # 30-governance and the workloads find these by name, so a change here
  # breaks them without an error in this module.
  assert {
    condition     = output.log_analytics_workspace_name == "log-management-prod-plc-001"
    error_message = "The workspace name changed. The governance layer looks it up by name."
  }

  assert {
    condition     = output.vm_data_collection_rule_name == "dcr-vm-prod-plc-001"
    error_message = "The data collection rule name changed. The governance layer looks it up by name."
  }

  assert {
    condition     = output.ama_identity_name == "id-ama-prod-plc-001"
    error_message = "The Azure Monitor Agent identity name changed. Governance and workloads look it up by name."
  }
}

run "workspace_id_for_its_own_diagnostic_setting" {
  command = plan

  assert {
    condition     = local.log_analytics_workspace_id == "/subscriptions/33333333-3333-3333-3333-333333333333/resourceGroups/rg-management-prod-plc-001/providers/Microsoft.OperationalInsights/workspaces/log-management-prod-plc-001"
    error_message = "The workspace ID that the diagnostic setting sends to doesn't match the workspace."
  }
}

run "tags" {
  command = plan

  variables {
    tags = { cost_center = "it" }
  }

  assert {
    condition = (
      local.tags.managed_by == "terraform" &&
      local.tags.layer == "10-management" &&
      local.tags.owner == "platform-team" &&
      local.tags.cost_center == "it"
    )
    error_message = "Every resource needs managed_by, layer, and owner, plus the caller's tags."
  }
}

run "rejects_a_subscription_id_that_is_not_a_guid" {
  command = plan

  variables {
    subscription_id = "management"
  }

  expect_failures = [var.subscription_id]
}

run "rejects_retention_below_30_days" {
  command = plan

  variables {
    log_retention_in_days = 7
  }

  expect_failures = [var.log_retention_in_days]
}

run "rejects_an_empty_owner" {
  command = plan

  variables {
    owner = " "
  }

  expect_failures = [var.owner]
}
