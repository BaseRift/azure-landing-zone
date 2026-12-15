module "bootstrap" {
  source = "../../../modules/bootstrap"

  location                  = var.location
  environment               = var.environment
  instance                  = var.instance
  owner                     = var.owner
  tags                      = var.tags
  tenant_id                 = var.tenant_id
  github_subject_prefix     = var.github_subject_prefix
  assign_pipeline_roles     = var.assign_pipeline_roles
  create_state_storage      = var.create_state_storage
  local_operator_object_ids = var.local_operator_object_ids
}
