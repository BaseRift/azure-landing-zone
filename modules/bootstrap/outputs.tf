output "resource_group_name" {
  description = "Name of the bootstrap resource group."
  value       = azurerm_resource_group.bootstrap.name
}

output "github_identity_client_ids" {
  description = "Client IDs of the pipeline identities, keyed by stage (plan, apply). GitHub Actions uses them as AZURE_CLIENT_ID."
  value       = { for key, identity in azurerm_user_assigned_identity.github : key => identity.client_id }
}

output "github_identity_principal_ids" {
  description = "Principal (object) IDs of the pipeline identities, keyed by stage. Use them for Azure role assignments."
  value       = { for key, identity in azurerm_user_assigned_identity.github : key => identity.principal_id }
}

output "github_oidc_subjects" {
  description = "OIDC subjects each identity trusts, keyed by stage. Compare them with the subject in a failed sign-in's error message."
  value       = { for key, identity in local.identities : key => identity.subject }
}

output "state_storage_account_name" {
  description = "Name of the state storage account, or null when create_state_storage is false."
  value       = one(azurerm_storage_account.state[*].name)
}

output "state_container_name" {
  description = "Name of the state blob container, or null when create_state_storage is false."
  value       = one(azurerm_storage_container.tfstate[*].name)
}
