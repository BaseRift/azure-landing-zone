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

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.management_subscription_id))
    error_message = "management_subscription_id must be a GUID."
  }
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

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "owner can't be empty."
  }
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "permanently_delete_workspace_on_destroy" {
  description = "Delete the workspace permanently when Terraform destroys or replaces it, so that its name is free right away. When false, Azure soft-deletes the workspace for 14 days, and you can recover it with its data."
  type        = bool
  default     = false
}

variable "log_retention_in_days" {
  description = "How many days the workspace keeps data. 30 stays within the retention included in the ingestion price."
  type        = number
  default     = 30

  validation {
    condition     = var.log_retention_in_days >= 30 && var.log_retention_in_days <= 730
    error_message = "log_retention_in_days must be between 30 and 730."
  }
}

variable "log_daily_quota_gb" {
  description = "Daily ingestion cap in GB, or null for no cap. When the workspace reaches the cap, it stops collecting all data, including security logs, until the next day."
  type        = number
  default     = null

  validation {
    condition     = var.log_daily_quota_gb == null || try(var.log_daily_quota_gb > 0, false)
    error_message = "log_daily_quota_gb must be null or greater than 0."
  }
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}
