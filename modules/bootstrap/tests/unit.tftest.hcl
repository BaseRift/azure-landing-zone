# Offline tests: a mocked azurerm provider, no Azure sign-in, no cost. random
# runs offline as it is. They check what a pipeline and the other layers
# depend on: the names, the OIDC subjects, the pipeline roles, and who can
# write state.
# Run from modules/bootstrap: terraform init, then terraform test.

mock_provider "azurerm" {
  # The provider checks the format of the IDs that one resource passes to the
  # next, so a mocked apply needs IDs that look like Azure's.
  mock_resource "azurerm_resource_group" {
    defaults = {
      id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-bootstrap-prod-plc-001"
    }
  }

  mock_resource "azurerm_user_assigned_identity" {
    defaults = {
      id           = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-bootstrap-prod-plc-001/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-github-prod-plc-001"
      principal_id = "22222222-2222-2222-2222-222222222222"
    }
  }

  mock_resource "azurerm_storage_account" {
    defaults = {
      id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/rg-bootstrap-prod-plc-001/providers/Microsoft.Storage/storageAccounts/sttfstateprodplca1b2"
    }
  }
}

variables {
  location    = "polandcentral"
  environment = "prod"
  instance    = "001"
  owner       = "platform-team"
  tenant_id   = "33333333-3333-3333-3333-333333333333"

  # The immutable format that GitHub uses for repositories created after
  # July 15, 2026. See docs/adr/0024.
  github_subject_prefix = "repo:contoso@123456/azure-landing-zone@654321"
}

run "names_and_oidc_subjects" {
  command = plan

  assert {
    condition     = output.resource_group_name == "rg-bootstrap-prod-plc-001"
    error_message = "The resource group name changed."
  }

  assert {
    condition = (
      azurerm_user_assigned_identity.github["plan"].name == "id-github-plan-prod-plc-001" &&
      azurerm_user_assigned_identity.github["apply"].name == "id-github-apply-prod-plc-001"
    )
    error_message = "The identity names changed. A pipeline's role assignments refer to them."
  }

  # Plan runs from main with no GitHub environment. Only a job in the
  # protected environment can sign in as the apply identity.
  assert {
    condition = (
      azurerm_federated_identity_credential.github["plan"].subject == "repo:contoso@123456/azure-landing-zone@654321:ref:refs/heads/main" &&
      azurerm_federated_identity_credential.github["apply"].subject == "repo:contoso@123456/azure-landing-zone@654321:environment:prod"
    )
    error_message = "The OIDC subjects changed. GitHub Actions can't sign in with a subject that doesn't match."
  }

  assert {
    condition = (
      local.tags.managed_by == "terraform" &&
      local.tags.layer == "bootstrap" &&
      local.tags.owner == "platform-team"
    )
    error_message = "Every resource needs managed_by, layer, and owner."
  }
}

# Reader for plan and Owner for apply, at the Tenant Root Group, because
# 30-governance creates alz under it.
run "pipeline_roles" {
  command = plan

  assert {
    condition = (
      azurerm_role_assignment.pipeline["plan"].role_definition_name == "Reader" &&
      azurerm_role_assignment.pipeline["apply"].role_definition_name == "Owner"
    )
    error_message = "The plan identity must get Reader and the apply identity Owner. See docs/adr/0024."
  }

  assert {
    condition = alltrue([
      for assignment in azurerm_role_assignment.pipeline :
      assignment.scope == "/providers/Microsoft.Management/managementGroups/33333333-3333-3333-3333-333333333333"
    ])
    error_message = "The pipeline roles must be assigned at the Tenant Root Group."
  }
}

run "no_pipeline_roles_when_off" {
  command = plan

  variables {
    assign_pipeline_roles = false
  }

  assert {
    condition     = length(azurerm_role_assignment.pipeline) == 0
    error_message = "assign_pipeline_roles = false must create no pipeline role assignments."
  }
}

run "no_state_storage_by_default" {
  command = plan

  assert {
    condition     = output.state_storage_account_name == null && length(azurerm_role_assignment.state_blob_writer) == 0
    error_message = "State storage must stay off until create_state_storage is true."
  }
}

run "state_storage" {
  # Apply, so random_string has a value. The azurerm provider is mocked, so
  # nothing reaches Azure.
  command = apply

  variables {
    create_state_storage      = true
    local_operator_object_ids = ["99999999-9999-9999-9999-999999999999"]
  }

  assert {
    condition     = can(regex("^sttfstateprodplc[a-z0-9]{4}$", output.state_storage_account_name))
    error_message = "The storage account name must follow ADR 0001: 3 to 24 lowercase letters and digits."
  }

  assert {
    condition = (
      azurerm_storage_account.state[0].shared_access_key_enabled == false &&
      azurerm_storage_account.state[0].min_tls_version == "TLS1_2"
    )
    error_message = "The state storage account must turn off shared keys and require TLS 1.2."
  }

  # Both identities, because plan takes a lease on the state blob, and the
  # operator who runs Terraform locally.
  assert {
    condition = toset(keys(azurerm_role_assignment.state_blob_writer)) == toset([
      "github-plan", "github-apply", "operator-99999999-9999-9999-9999-999999999999",
    ])
    error_message = "Storage Blob Data Contributor must go to both identities and each local operator."
  }
}

run "rejects_an_empty_owner" {
  command = plan

  variables {
    owner = " "
  }

  expect_failures = [var.owner]
}

# A trailing colon would make every subject wrong, and a value without repo:
# isn't a GitHub subject at all.
run "rejects_a_malformed_subject_prefix" {
  command = plan

  variables {
    github_subject_prefix = "repo:contoso/azure-landing-zone:"
  }

  expect_failures = [var.github_subject_prefix]
}

run "rejects_a_prefix_without_repo" {
  command = plan

  variables {
    github_subject_prefix = "contoso/azure-landing-zone"
  }

  expect_failures = [var.github_subject_prefix]
}
