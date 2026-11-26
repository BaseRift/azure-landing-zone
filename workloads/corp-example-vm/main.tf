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

# The workload team's own group, apart from the platform team's network group.
module "resource_group" {
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "0.5.0"

  name             = local.resource_group_name
  location         = var.location
  tags             = local.tags
  enable_telemetry = var.enable_telemetry
}

# No diagnostic settings here: the Deploy-Diag-LogsCat policy adds them.
# See docs/adr/0007.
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

  network_interfaces = {
    primary = {
      name = local.nic_name
      ip_configurations = {
        primary = {
          name                          = "ipconfig-${local.nic_name}"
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
