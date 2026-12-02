module "naming" {
  source = "../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

# The subnet comes from landing-zones/corp-example. Looking it up makes the plan
# fail early if that layer isn't deployed yet.
data "azapi_resource" "app_subnet" {
  type = "Microsoft.Network/virtualNetworks/subnets@2024-05-01"
  name = local.spoke_app_subnet_name
  parent_id = provider::azapi::resource_group_resource_id(
    var.workload_subscription_id,
    local.spoke_resource_group_name,
    "Microsoft.Network/virtualNetworks",
    [local.spoke_virtual_network_name],
  )
}

# The VM monitoring policy attaches this identity to every VM, for the Azure
# Monitor Agent. Declaring it here too stops Terraform from removing it on the
# next apply. The lookup fails early if 10-management isn't deployed.
data "azapi_resource" "ama_identity" {
  type      = "Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31"
  name      = local.ama_managed_identity_name
  parent_id = provider::azapi::subscription_resource_id(var.management_subscription_id, "Microsoft.Resources/resourceGroups", [local.management_resource_group_name])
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

# No monitoring settings here. A VM has no resource logs for a diagnostic
# setting, and the Deploy-VM-Monitoring policy installs the Azure Monitor Agent
# and links the 10-management data collection rule. See docs/adr/0014.
module "virtual_machine" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.22.1"

  name                = local.vm_name
  computer_name       = var.computer_name
  location            = var.location
  resource_group_name = module.resource_group.name
  zone                = var.zone
  tags                = local.tags
  enable_telemetry    = var.enable_telemetry

  os_type              = "Windows"
  sku_size             = var.vm_size
  disk_controller_type = var.disk_controller_type

  # Azure Edition is the Windows Server edition that Microsoft builds for Azure.
  # The small-disk image fits a 32 GiB disk, the cheapest Standard SSD size.
  source_image_reference = {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2025-datacenter-azure-edition-smalldisk"
    version   = "latest"
  }

  os_disk = {
    name                 = local.os_disk_name
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    delete_option        = "Delete"
  }

  # Trusted Launch: secure boot and a virtual TPM. It's free, and it needs a
  # generation 2 image.
  secure_boot_enabled        = true
  vtpm_enabled               = true
  encryption_at_host_enabled = true

  # The module generates the password and keeps it in state. Never print it;
  # reset it with the Azure CLI. See README.md.
  account_credentials = {
    admin_credentials = {
      username                           = var.admin_username
      generate_admin_password_or_ssh_key = true
    }
    # Applies only to Linux. Windows always signs in with a password, and the
    # module rejects false for Windows.
    password_authentication_disabled = true
  }

  # Microsoft Entra ID sign-in. The extension joins the VM to Microsoft Entra ID,
  # and it needs the system-assigned identity to do that. See README.md.
  # The user-assigned identity is the one the monitoring policy attaches.
  managed_identities = {
    system_assigned            = true
    user_assigned_resource_ids = [data.azapi_resource.ama_identity.id]
  }

  extensions = {
    entra_login = {
      name                       = "AADLoginForWindows"
      publisher                  = "Microsoft.Azure.ActiveDirectory"
      type                       = "AADLoginForWindows"
      type_handler_version       = "2.2"
      auto_upgrade_minor_version = true
    }
  }

  network_interfaces = {
    primary = {
      name = local.nic_name
      ip_configurations = {
        primary = {
          name                          = local.nic_ip_configuration_name
          private_ip_subnet_resource_id = data.azapi_resource.app_subnet.id
          # The corp policy Deny-Public-IP-On-NIC blocks public IPs anyway.
          create_public_ip_address = false
        }
      }
    }
  }

  # Managed boot diagnostics, so the serial console works without Bastion.
  boot_diagnostics = true

  shutdown_schedules = var.enable_auto_shutdown ? {
    daily = {
      daily_recurrence_time = var.auto_shutdown_time
      timezone              = var.auto_shutdown_timezone
      enabled               = true
    }
  } : {}
}

# Test web app, the back end for a later Application Gateway. It's reachable
# only through its private endpoint, because Deny-Public-Endpoints on alz-corp
# rejects public network access. See README.md.
module "app_service_plan" {
  source  = "Azure/avm-res-web-serverfarm/azurerm"
  version = "2.1.0"
  count   = var.enable_web_app ? 1 : 0

  name             = local.app_service_plan_name
  location         = var.location
  parent_id        = module.resource_group.resource_id
  tags             = local.tags
  enable_telemetry = var.enable_telemetry

  os_type  = "Linux"
  sku_name = var.web_app_sku_name

  # The module defaults to three workers with zone balancing, which triples the
  # cost, and Basic plans don't support zone balancing.
  worker_count           = 1
  zone_balancing_enabled = false
}

# No diagnostic settings here: Deploy-Diag-AppService in 30-governance sends
# the app's logs to the central workspace. See docs/adr/0016.
module "web_app" {
  source  = "Azure/avm-res-web-site/azurerm"
  version = "0.25.1"
  count   = var.enable_web_app ? 1 : 0

  name                     = local.web_app_name
  location                 = var.location
  parent_id                = module.resource_group.resource_id
  service_plan_resource_id = module.app_service_plan[0].resource_id
  tags                     = local.tags
  enable_telemetry         = var.enable_telemetry

  kind    = "webapp"
  os_type = "Linux"

  public_network_access_enabled = false
  https_only                    = true

  # Deployments sign in with Microsoft Entra ID, not shared credentials.
  ftp_publish_basic_authentication_enabled = false
  scm_publish_basic_authentication_enabled = false

  # No code is deployed, so the runtime serves App Service's default page.
  site_config = {
    always_on           = true
    ftps_state          = "Disabled"
    minimum_tls_version = "1.2"
    application_stack = {
      node = {
        node_version = "24-lts"
      }
    }
  }

  # Deploy-Private-DNS-Zones on alz-corp registers the endpoint in the hub's
  # privatelink.azurewebsites.net zone, so Terraform doesn't manage the zone group.
  private_endpoints_manage_dns_zone_group = false
  private_endpoints = {
    sites = {
      name                   = local.web_private_endpoint_name
      network_interface_name = local.web_private_endpoint_nic
      subnet_resource_id     = data.azapi_resource.app_subnet.id
      tags                   = local.tags
    }
  }
}
