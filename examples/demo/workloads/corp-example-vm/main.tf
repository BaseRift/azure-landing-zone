module "naming" {
  source = "../../../../modules/naming"

  location     = var.location
  environment  = var.environment
  instance     = var.instance
  landing_zone = var.landing_zone
  subnet_keys  = ["app"]
}

# The subnet comes from landing-zones/corp-example. Looking it up makes the plan
# fail early if that layer isn't deployed yet. Only the VM needs it.
data "azapi_resource" "app_subnet" {
  count = var.enable_vm ? 1 : 0

  type      = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  name      = local.spoke_app_subnet_name
  parent_id = local.spoke_virtual_network_id
}

# The workload team's own group, apart from the platform team's network group.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.5.0"

  name             = local.resource_group_name
  location         = var.location
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  # Resource group scope, not VM scope: Entra sign-in through Bastion also
  # needs read access to the VM's NIC, and the role includes it.
  role_assignments = {
    for key, principal in var.vm_admin_login_principals : "vm_admin_login_${key}" => {
      role_definition_id_or_name = "Virtual Machine Administrator Login"
      principal_id               = principal.principal_id
      principal_type             = principal.principal_type
    }
  }
}
