variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant to build the management group hierarchy in. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "management_subscription_id" {
  description = "ID of the management subscription. This layer places it in the alz-management management group. 10-management creates the Log Analytics workspace in it before this layer runs."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.management_subscription_id))
    error_message = "management_subscription_id must be a GUID."
  }
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription. This layer places it in the alz-connectivity management group. 20-connectivity deploys the hub network in it first."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.connectivity_subscription_id))
    error_message = "connectivity_subscription_id must be a GUID."
  }

  validation {
    condition     = lower(var.connectivity_subscription_id) != lower(var.management_subscription_id)
    error_message = "connectivity_subscription_id must differ from management_subscription_id. Each platform area gets its own subscription."
  }
}

variable "location" {
  description = "Azure region for the policy assignments' managed identities and the platform resources, for example, polandcentral."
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
  description = "Azure regions where resources can be created. The built-in Allowed locations policy already exempts the global location."
  type        = list(string)
  default     = ["polandcentral"]

  validation {
    condition     = length(var.allowed_locations) > 0
    error_message = "allowed_locations needs at least one region."
  }
}

variable "security_contact_email" {
  description = "Email address that Microsoft Defender for Cloud sends security alerts to."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.security_contact_email))
    error_message = "security_contact_email must be a valid email address."
  }
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}
