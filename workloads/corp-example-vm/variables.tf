variable "tenant_id" {
  description = "ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.tenant_id))
    error_message = "tenant_id must be a GUID."
  }
}

variable "workload_subscription_id" {
  description = "ID of the workload subscription. landing-zones/corp-example must have created the spoke network in it."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.workload_subscription_id))
    error_message = "workload_subscription_id must be a GUID."
  }
}

variable "landing_zone" {
  description = "The workload value of the landing zone that holds the spoke network. This layer builds the spoke's names from it."
  type        = string
  default     = "corp-example"
}

variable "workload" {
  description = "Workload component of this layer's resource names."
  type        = string
  default     = "corp-example-vm"
}

variable "location" {
  description = "Azure region for the VM. Use the spoke network's region."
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

variable "owner" {
  description = "Person or team that owns these resources. Used for the owner tag."
  type        = string

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "owner can't be empty."
  }
}

variable "tags" {
  description = "Extra tags to add to every resource."
  type        = map(string)
  default     = {}
}

variable "vm_size" {
  description = "VM size. Standard_D2als_v6 has 2 vCPUs and 4 GiB, with no CPU credits. Standard_B2s_v2 costs less, but a new subscription can have no quota for it. See README.md."
  type        = string
  default     = "Standard_D2als_v6"
}

variable "disk_controller_type" {
  description = "Disk controller for the VM: NVMe or SCSI. It must match vm_size. v6 sizes such as Standard_D2als_v6 support only NVMe, and B-series v2 sizes support only SCSI."
  type        = string
  default     = "NVMe"

  validation {
    condition     = contains(["NVMe", "SCSI"], var.disk_controller_type)
    error_message = "disk_controller_type must be NVMe or SCSI."
  }
}

variable "zone" {
  description = "Availability zone for the VM: 1, 2, or 3. The VM and its disk stay in this zone."
  type        = string
  default     = "1"

  validation {
    condition     = contains(["1", "2", "3"], var.zone)
    error_message = "zone must be 1, 2, or 3."
  }
}

variable "computer_name" {
  description = "Windows computer name. Windows allows at most 15 characters."
  type        = string
  default     = "corpex-vm-001"

  validation {
    condition     = can(regex("^[a-zA-Z0-9-]{1,15}$", var.computer_name)) && !can(regex("^[0-9]+$", var.computer_name))
    error_message = "computer_name must be 1 to 15 letters, numbers, or hyphens, and can't be only numbers."
  }
}

variable "admin_username" {
  description = "Name of the local administrator account. Azure rejects common names such as admin and administrator."
  type        = string
  default     = "localadmin"
}

variable "enable_auto_shutdown" {
  description = "Shut down the VM every day at auto_shutdown_time, to cut compute cost. Azure doesn't offer the Microsoft.DevTestLab/schedules resource in every region, including Poland Central, so it's off by default. See README.md."
  type        = bool
  default     = false

  validation {
    condition     = !(var.enable_auto_shutdown && var.location == "polandcentral")
    error_message = "Azure doesn't offer auto-shutdown schedules (Microsoft.DevTestLab/schedules) in polandcentral. Keep enable_auto_shutdown = false, and deallocate the VM when you don't need it."
  }
}

variable "auto_shutdown_time" {
  description = "Daily shutdown time, in 24-hour hhmm format, for example, 1900."
  type        = string
  default     = "1900"

  validation {
    condition     = can(regex("^([01][0-9]|2[0-3])[0-5][0-9]$", var.auto_shutdown_time))
    error_message = "auto_shutdown_time must be hhmm in 24-hour format, for example, 1900."
  }
}

variable "auto_shutdown_timezone" {
  description = "Windows time zone ID for auto_shutdown_time, for example, Central European Standard Time."
  type        = string
  default     = "Central European Standard Time"
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}

variable "vm_admin_login_principals" {
  description = "Microsoft Entra users or groups that sign in to the VM as administrators, keyed by a short name. Each gets the Virtual Machine Administrator Login role on the resource group. Use member accounts or groups of the VM's tenant: guest (B2B) accounts can't sign in. Prefer groups over individual users. To change a principal, add a new key."
  type = map(object({
    principal_id   = string
    principal_type = optional(string, "Group")
  }))
  default = {}

  validation {
    condition     = alltrue([for p in values(var.vm_admin_login_principals) : can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", p.principal_id))])
    error_message = "Each principal_id must be a GUID: the object ID of a Microsoft Entra user or group."
  }

  validation {
    condition     = alltrue([for p in values(var.vm_admin_login_principals) : contains(["User", "Group"], p.principal_type)])
    error_message = "principal_type must be User or Group."
  }
}

variable "enable_static_web_app" {
  description = "Create an Azure Static Web App on the Free plan, and deploy the documentation site in site/ to it. The plan is free, but the site is public. Off by default. Needs Pandoc and Node.js on the machine that runs apply. See README.md."
  type        = bool
  default     = false
}

variable "site_location" {
  description = "Azure region for the Static Web App's control plane. Static Web Apps isn't offered in Poland Central, and Azure can refuse a region for a subscription that it lists, as it did for West Europe; then pick another, such as eastus2. The content is served from global edge locations either way. The region must also be in allowed_locations of 30-governance."
  type        = string
  default     = "westeurope"

  validation {
    # The regions that the Microsoft.Web resource provider lists for Static Web Apps.
    condition     = contains(["westeurope", "centralus", "eastus2", "westus2", "eastasia"], var.site_location)
    error_message = "site_location must be a region that offers Static Web Apps: westeurope, centralus, eastus2, westus2, or eastasia."
  }
}
