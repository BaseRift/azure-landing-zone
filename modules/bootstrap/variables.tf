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

variable "github_subject_prefix" {
  description = "Start of the OIDC subject that GitHub issues for the repository the pipeline runs in, for example, repo:contoso@123456/azure-landing-zone@654321. Read it with `gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix`. Repositories created after July 15, 2026 include owner and repository IDs, so don't build it by hand. See docs/adr/0024."
  type        = string

  validation {
    condition     = can(regex("^repo:[^:\\s]+/[^:\\s]+$", var.github_subject_prefix))
    error_message = "github_subject_prefix must look like repo:<owner>/<repo>, with no trailing colon. Copy sub_claim_prefix from the gh api command in the description."
  }
}

variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. The Tenant Root Group has the same ID, and the pipeline roles are assigned there."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "assign_pipeline_roles" {
  description = "Give the plan identity Reader and the apply identity Owner at the Tenant Root Group. Whoever applies bootstrap then needs to assign roles there, for example through elevated access. Set false to assign them another way. See docs/adr/0024."
  type        = bool
  default     = true
}

variable "create_state_storage" {
  description = "Create the storage account for remote Terraform state. The deployment workflows need it. See docs/adr/0024."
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
