locals {
  # <type>-<workload>-<env>-<region>-<instance>. modules/naming builds the
  # shared parts, so every layer uses the same region codes. See docs/adr/0001.
  abbr        = module.naming.abbreviations
  region_code = module.naming.region_code
  name_suffix = module.naming.name_suffix

  resource_group_name = "${local.abbr.resource_group}-bootstrap-${local.name_suffix}"

  # One identity per pipeline stage. Plan can only read; apply can change
  # things. Plan runs only from main, with no GitHub environment. Apply runs
  # only in the protected environment. See docs/adr/0024.
  identities = {
    plan = {
      name    = "${local.abbr.managed_identity}-github-plan-${local.name_suffix}"
      subject = "${var.github_subject_prefix}:ref:refs/heads/main"
      role    = "Reader"
    }
    apply = {
      name    = "${local.abbr.managed_identity}-github-apply-${local.name_suffix}"
      subject = "${var.github_subject_prefix}:environment:${var.environment}"
      # Owner, not Contributor: 30-governance creates role assignments for
      # policy identities, and moves subscriptions out of the root group.
      role = "Owner"
    }
  }

  # The Tenant Root Group's ID is the tenant ID. 30-governance creates alz
  # under it, so the roles can't sit lower.
  tenant_root_group_id = "/providers/Microsoft.Management/managementGroups/${var.tenant_id}"

  # Storage names: 3-24 lowercase letters and digits, globally unique.
  # The random suffix exists only when the storage account does.
  storage_account_name = var.create_state_storage ? "${local.abbr.storage_account}tfstate${var.environment}${local.region_code}${random_string.storage_suffix[0].result}" : null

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
