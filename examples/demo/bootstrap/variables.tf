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

variable "github_subject_prefix" {
  description = "Start of the OIDC subject GitHub issues for the repository the pipeline runs in. Read it with `gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix`."
  type        = string
}

variable "assign_pipeline_roles" {
  description = "Give the pipeline identities their roles at the Tenant Root Group. Needs elevated access when you apply."
  type        = bool
  default     = true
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
  description = "Create the storage account for remote Terraform state. The deployment workflows need it."
  type        = bool
  default     = false
}

variable "local_operator_object_ids" {
  description = "Microsoft Entra object IDs of people who run Terraform locally and need to read and write state."
  type        = list(string)
  default     = []
}
