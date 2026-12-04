# The data collection rule and identity come from 10-management. Policy role
# assignments are created on both, so plain IDs aren't enough.
data "azapi_resource" "vm_data_collection_rule" {
  count = var.enable_vm_monitoring ? 1 : 0

  type      = "Microsoft.Insights/dataCollectionRules@2023-03-11"
  name      = local.vm_data_collection_rule_name
  parent_id = local.management_resource_group_id
}

data "azapi_resource" "ama_identity" {
  count = var.enable_vm_monitoring ? 1 : 0

  type      = "Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31"
  name      = local.ama_managed_identity_name
  parent_id = local.management_resource_group_id
}

# The policies attach the 10-management identity to each VM. Azure checks the
# assign permission on the identity itself, which sits in the management
# subscription, outside the scope where avm-ptn-alz grants the policy roles.
resource "azapi_resource" "ama_identity_operator" {
  for_each = local.vm_monitoring_assignment_keys

  type      = "Microsoft.Authorization/roleAssignments@2022-04-01"
  name      = uuidv5("url", "${data.azapi_resource.ama_identity[0].id}/${each.key}")
  parent_id = data.azapi_resource.ama_identity[0].id

  body = {
    properties = {
      roleDefinitionId = provider::azapi::subscription_resource_id(var.management_subscription_id, "Microsoft.Authorization/roleDefinitions", [local.role_definition_ids.managed_identity_operator])
      principalId      = module.alz.policy_assignment_identity_ids[each.key]
      # Skips the lookup that fails while a new identity replicates in
      # Microsoft Entra ID.
      principalType = "ServicePrincipal"
    }
  }
}
