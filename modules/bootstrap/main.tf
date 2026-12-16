module "naming" {
  source = "../naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

resource "azurerm_resource_group" "bootstrap" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.tags
}

# -----------------------------------------------------------------------------
# Identities for the future GitHub Actions pipeline
# -----------------------------------------------------------------------------

resource "azurerm_user_assigned_identity" "github" {
  for_each = local.identities

  name                = each.value.name
  location            = azurerm_resource_group.bootstrap.location
  resource_group_name = azurerm_resource_group.bootstrap.name
  tags                = local.tags
}

# OIDC trust: GitHub Actions can sign in as the identity without any stored
# secret, but only from the repository and context named in the subject.
resource "azurerm_federated_identity_credential" "github" {
  for_each = local.identities

  name                      = "github-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.github[each.key].id
  issuer                    = "https://token.actions.githubusercontent.com"
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = each.value.subject
}

resource "azurerm_role_assignment" "pipeline" {
  for_each = var.assign_pipeline_roles ? local.identities : {}

  scope                = local.tenant_root_group_id
  role_definition_name = each.value.role
  principal_id         = azurerm_user_assigned_identity.github[each.key].principal_id
  # Skips a directory lookup that can fail while a new identity replicates.
  principal_type = "ServicePrincipal"
}

# -----------------------------------------------------------------------------
# Remote state storage (off until the state migration, see docs/adr/0002)
# -----------------------------------------------------------------------------

resource "random_string" "storage_suffix" {
  count = var.create_state_storage ? 1 : 0

  length  = 4
  lower   = true
  upper   = false
  numeric = true
  special = false
}

resource "azurerm_storage_account" "state" {
  # GitHub-hosted runners reach the account over the internet, so it can't be
  # private. Shared keys are off, so only Microsoft Entra ID sign-ins get in.
  #checkov:skip=CKV_AZURE_59:GitHub-hosted runners need public network access; Entra ID is the only way in
  #checkov:skip=CKV2_AZURE_33:A private endpoint needs self-hosted runners and adds monthly cost
  #checkov:skip=CKV_AZURE_206:ZRS keeps three copies across zones; versioning recovers a bad apply
  #checkov:skip=CKV2_AZURE_1:Storage already encrypts at rest; a customer key adds a key vault to run, and losing the key locks you out of the state
  #checkov:skip=CKV_AZURE_33:The account holds no queues
  count = var.create_state_storage ? 1 : 0

  name                     = local.storage_account_name
  resource_group_name      = azurerm_resource_group.bootstrap.name
  location                 = azurerm_resource_group.bootstrap.location
  account_tier             = "Standard"
  account_replication_type = "ZRS"
  account_kind             = "StorageV2"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false

  blob_properties {
    # Versioning keeps every earlier state file, so you can recover from a bad apply.
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = local.tags
}

resource "azurerm_storage_container" "tfstate" {
  # A known gap: nothing logs reads of the state yet. Deploy-Diag-LogsCat
  # doesn't cover blob services.
  #checkov:skip=CKV2_AZURE_21:Blob read logs are a known gap, listed in docs/security-baseline.md
  count = var.create_state_storage ? 1 : 0

  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state[0].id
  container_access_type = "private"
}

resource "azurerm_role_assignment" "state_blob_writer" {
  for_each = var.create_state_storage ? local.state_blob_writers : {}

  scope                = azurerm_storage_account.state[0].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value
}
