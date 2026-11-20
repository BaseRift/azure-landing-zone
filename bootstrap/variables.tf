variable "subscription_id" {
  description = "ID of the subscription that holds the bootstrap resources."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.subscription_id))
    error_message = "subscription_id must be a GUID."
  }
}

variable "location" {
  description = "Azure region for the bootstrap resources, for example, polandcentral."
  type        = string
  default     = "polandcentral"
}

variable "environment" {
  description = "Environment component of resource names. Also the name of the GitHub environment whose jobs can sign in as the apply identity."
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

variable "github_org" {
  description = "GitHub organization or user that owns the repository the pipeline runs in."
  type        = string
}

variable "github_repo" {
  description = "Name of the GitHub repository the pipeline runs in."
  type        = string
}

variable "create_state_storage" {
  description = "Create the storage account for remote Terraform state. Keep false while state is local. See docs/adr/0002."
  type        = bool
  default     = false
}

variable "local_operator_object_ids" {
  description = "Object IDs of Microsoft Entra users or groups that run Terraform locally. They get Storage Blob Data Contributor on the state storage account."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}
