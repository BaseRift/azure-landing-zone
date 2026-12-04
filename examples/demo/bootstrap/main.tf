module "bootstrap" {
  source = "../../../modules/bootstrap"

  location                  = var.location
  environment               = var.environment
  instance                  = var.instance
  owner                     = var.owner
  tags                      = var.tags
  github_org                = var.github_org
  github_repo               = var.github_repo
  create_state_storage      = var.create_state_storage
  local_operator_object_ids = var.local_operator_object_ids
}
