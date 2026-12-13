module "management" {
  source = "../../../../modules/management"

  subscription_id       = var.management_subscription_id
  location              = var.location
  environment           = var.environment
  instance              = var.instance
  owner                 = var.owner
  tags                  = var.tags
  log_retention_in_days = var.log_retention_in_days
  log_daily_quota_gb    = var.log_daily_quota_gb
  enable_telemetry      = var.enable_telemetry
}
