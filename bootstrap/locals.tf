locals {
  # CAF doesn't publish region codes, so this map defines them. See docs/adr/0001.
  region_codes = {
    polandcentral      = "plc"
    westeurope         = "weu"
    northeurope        = "neu"
    swedencentral      = "sdc"
    germanywestcentral = "gwc"
    uksouth            = "uks"
  }

  region_code = local.region_codes[var.location]

  # <type>-<workload>-<env>-<region>-<instance>
  name_suffix = "${var.environment}-${local.region_code}-${var.instance}"

  resource_group_name = "rg-bootstrap-${local.name_suffix}"

  # One identity per pipeline stage. Plan can only read; apply can change
  # things. Separate identities can get different permissions.
  identities = {
    plan = {
      name    = "id-github-plan-${local.name_suffix}"
      subject = "repo:${var.github_org}/${var.github_repo}:pull_request"
    }
    apply = {
      name    = "id-github-apply-${local.name_suffix}"
      subject = "repo:${var.github_org}/${var.github_repo}:environment:${var.environment}"
    }
  }

  # Storage names: 3-24 lowercase letters and digits, globally unique.
  # The random suffix exists only when the storage account does.
  storage_account_name = var.create_state_storage ? "sttfstate${var.environment}${local.region_code}${random_string.storage_suffix[0].result}" : null

  # Everyone who reads and writes state blobs.
  state_blob_writers = merge(
    { for key, identity in azurerm_user_assigned_identity.github : "github-${key}" => identity.principal_id },
    { for id in var.local_operator_object_ids : "operator-${id}" => id },
  )

  tags = merge(var.tags, {
    managed_by = "terraform"
    layer      = "bootstrap"
    owner      = var.owner
  })
}
