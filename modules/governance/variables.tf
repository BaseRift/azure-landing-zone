variable "management_subscription_id" {
  description = "ID of the management subscription. This layer places it in the alz-management management group. 10-management creates the Log Analytics workspace in it before this layer runs."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.management_subscription_id))
    error_message = "management_subscription_id must be a GUID."
  }
}

variable "connectivity_subscription_id" {
  description = "ID of the connectivity subscription. This layer places it in the alz-connectivity management group. 20-connectivity deploys the hub network in it first."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", var.connectivity_subscription_id))
    error_message = "connectivity_subscription_id must be a GUID."
  }

  validation {
    condition     = lower(var.connectivity_subscription_id) != lower(var.management_subscription_id)
    error_message = "connectivity_subscription_id must differ from management_subscription_id. Each platform area gets its own subscription."
  }
}

variable "landing_zone_subscriptions" {
  description = "Landing zone subscriptions to place, keyed by a short, stable name such as corp-example. management_group is corp, online, or sandbox. Place a subscription here before you deploy anything into it, so its policies apply from the start."
  type = map(object({
    subscription_id  = string
    management_group = string
  }))
  default = {}

  validation {
    condition     = alltrue([for lz in values(var.landing_zone_subscriptions) : can(regex("^[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$", lz.subscription_id))])
    error_message = "Every subscription_id in landing_zone_subscriptions must be a GUID."
  }

  validation {
    condition     = alltrue([for lz in values(var.landing_zone_subscriptions) : contains(["corp", "online", "sandbox"], lz.management_group)])
    error_message = "Every management_group in landing_zone_subscriptions must be corp, online, or sandbox."
  }

  validation {
    condition     = length(distinct([for lz in values(var.landing_zone_subscriptions) : lower(lz.subscription_id)])) == length(var.landing_zone_subscriptions)
    error_message = "A subscription can be in only one management group, so each subscription_id in landing_zone_subscriptions must be unique."
  }

  validation {
    condition = alltrue([
      for lz in values(var.landing_zone_subscriptions) :
      !contains([lower(var.management_subscription_id), lower(var.connectivity_subscription_id)], lower(lz.subscription_id))
    ])
    error_message = "A landing zone can't use the management or connectivity subscription. Platform and workloads need separate subscriptions."
  }
}

variable "location" {
  description = "Azure region for the policy assignments' managed identities and the platform resources, for example, polandcentral."
  type        = string
  default     = "polandcentral"
}

variable "environment" {
  description = "Environment component of the platform resource names that policies refer to."
  type        = string
  default     = "prod"
}

variable "instance" {
  description = "Three-digit instance component of the platform resource names that policies refer to."
  type        = string
  default     = "001"
}

variable "allowed_locations" {
  description = "Azure regions where resources can be created. The built-in Allowed locations policy already exempts the global location."
  type        = list(string)
  default     = ["polandcentral"]

  validation {
    condition     = length(var.allowed_locations) > 0
    error_message = "allowed_locations needs at least one region."
  }
}

variable "security_contact_email" {
  description = "Email address that Microsoft Defender for Cloud sends security alerts to."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.security_contact_email))
    error_message = "security_contact_email must be a valid email address."
  }
}

variable "enable_telemetry" {
  description = "Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo."
  type        = bool
  default     = false
}

variable "enable_vm_monitoring" {
  description = "Assign Deploy-VM-Monitoring and Deploy-VMSS-Monitoring to alz-landingzones and alz-platform, so every VM sends performance data, Windows events, and Linux syslog to the central workspace. On by default, because a landing zone without VM logs can't support operations or security investigations. The agent, rule, and identity are free, but each VM adds Log Analytics ingestion cost. Needs the data collection rule and identity from 10-management. See docs/adr/0014."
  type        = bool
  default     = true
}

variable "library_ref" {
  description = "The git ref in the alz provider's custom_url, such as v0.1.0, when the root loads this module's lib/ folder from a release. The plan fails when it doesn't match this module's release, so the policies always come from the same release as the code. Leave null when the root loads lib/ by a local path."
  type        = string
  default     = null
}
