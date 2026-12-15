output "resource_group_name" {
  description = "Name of the bootstrap resource group."
  value       = module.bootstrap.resource_group_name
}

output "github_identity_client_ids" {
  description = "Client IDs of the pipeline identities, keyed by stage. GitHub Actions uses them as AZURE_CLIENT_ID."
  value       = module.bootstrap.github_identity_client_ids
}

output "github_identity_principal_ids" {
  description = "Principal (object) IDs of the pipeline identities, keyed by stage."
  value       = module.bootstrap.github_identity_principal_ids
}

output "github_oidc_subjects" {
  description = "OIDC subjects each identity trusts, keyed by stage."
  value       = module.bootstrap.github_oidc_subjects
}

output "state_storage_account_name" {
  description = "Name of the state storage account, or null when create_state_storage is false."
  value       = module.bootstrap.state_storage_account_name
}

output "state_container_name" {
  description = "Name of the state blob container, or null when create_state_storage is false."
  value       = module.bootstrap.state_container_name
}
