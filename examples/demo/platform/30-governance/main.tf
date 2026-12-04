module "governance" {
  source = "../../../../modules/governance"

  management_subscription_id   = var.management_subscription_id
  connectivity_subscription_id = var.connectivity_subscription_id
  landing_zone_subscriptions   = var.landing_zone_subscriptions
  location                     = var.location
  environment                  = var.environment
  instance                     = var.instance
  allowed_locations            = var.allowed_locations
  security_contact_email       = var.security_contact_email
  enable_vm_monitoring         = var.enable_vm_monitoring
  enable_telemetry             = var.enable_telemetry
}
