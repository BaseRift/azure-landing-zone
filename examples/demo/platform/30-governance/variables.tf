variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant, because this layer changes the tenant root group."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

# Passed to modules/governance, which validates them and documents each one.

variable "management_subscription_id" {
  description = "ID of the management subscription."
  type        = string
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription."
  type        = string
}

variable "landing_zone_subscriptions" {
  description = "Landing zone subscriptions to place, keyed by a short, stable name. management_group is corp, online, or sandbox."
  type = map(object({
    subscription_id  = string
    management_group = string
  }))
  default = {}
}

variable "location" {
  description = "Azure region for the policy assignments' managed identities."
  type        = string
  default     = "polandcentral"
}

variable "environment" {
  description = "Environment component of the platform resource names that policies refer to."
  type        = string
  default     = "prod"
}

variable "instance" {
  description = "Three-digit instance component of the platform resource names that policies refer to."
  type        = string
  default     = "001"
}

variable "allowed_locations" {
  description = "Azure regions where resources can be created."
  type        = list(string)
  default     = ["polandcentral"]
}

variable "security_contact_email" {
  description = "Email address that Microsoft Defender for Cloud sends security alerts to."
  type        = string
}

variable "enable_vm_monitoring" {
  description = "Assign the VM monitoring policies. On by default. Each VM adds Log Analytics ingestion cost."
  type        = bool
  default     = true
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in."
  type        = bool
  default     = false
}
