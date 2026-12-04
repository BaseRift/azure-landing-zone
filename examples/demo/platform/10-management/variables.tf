variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "management_subscription_id" {
  description = "ID of the management subscription that holds the Log Analytics workspace."
  type        = string
}

variable "permanently_delete_workspace_on_destroy" {
  description = "Delete the workspace permanently when Terraform destroys or replaces it, so that its name is free right away. When false, Azure soft-deletes the workspace for 14 days, and you can recover it with its data."
  type        = bool
  default     = false
}

# Passed to modules/management, which validates them and documents each one.

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string
}

variable "location" {
  description = "Azure region for the management resources, for example, polandcentral."
  type        = string
  default     = "polandcentral"
}

variable "environment" {
  description = "Environment component of resource names."
  type        = string
  default     = "prod"
}

variable "instance" {
  description = "Three-digit instance component of resource names."
  type        = string
  default     = "001"
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "log_retention_in_days" {
  description = "How many days the workspace keeps data."
  type        = number
  default     = 30
}

variable "log_daily_quota_gb" {
  description = "Daily ingestion cap in GB, or null for no cap."
  type        = number
  default     = null
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in."
  type        = bool
  default     = false
}
