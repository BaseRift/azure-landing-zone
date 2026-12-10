variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "subscription_id" {
  description = "ID of the management subscription that holds the bootstrap resources."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.subscription_id))
    error_message = "subscription_id must be a GUID."
  }
}

# Passed to modules/bootstrap, which validates them and documents each one.

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string
}

variable "github_org" {
  description = "GitHub organization or user that owns the repository the pipeline runs in."
  type        = string
}

variable "github_repo" {
  description = "Name of the GitHub repository the pipeline runs in."
  type        = string
}

variable "location" {
  description = "Azure region for the bootstrap resources."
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

variable "create_state_storage" {
  description = "Create the storage account for remote Terraform state. Off until the state migration."
  type        = bool
  default     = false
}

variable "local_operator_object_ids" {
  description = "Microsoft Entra object IDs of people who run Terraform locally and need to read and write state."
  type        = list(string)
  default     = []
}
