output "resource_group_name" {
  description = "Name of the resource group that holds the VM."
  value       = module.resource_group.name
}

output "vm_id" {
  description = "Resource ID of the VM."
  value       = module.virtual_machine.resource_id
}

output "vm_name" {
  description = "Name of the VM resource in Azure."
  value       = module.virtual_machine.name
}

output "private_ip_address" {
  description = "Private IP address of the VM in the spoke's app subnet."
  value       = try(module.virtual_machine.network_interfaces["primary"].private_ip_address, null)
}

output "admin_username" {
  description = "Name of the local administrator account."
  value       = module.virtual_machine.admin_username
}

output "admin_password" {
  description = "Generated password of the local administrator. Copy it with terraform output -raw admin_password | Set-Clipboard, so it doesn't show on screen. See README.md."
  value       = module.virtual_machine.admin_password
  sensitive   = true
}

output "static_web_app_url" {
  description = "Address of the documentation site, or null when enable_static_web_app is false."
  value       = var.enable_static_web_app ? "https://${module.static_web_app[0].resource_uri}" : null
}
