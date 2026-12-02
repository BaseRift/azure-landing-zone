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

output "web_app_name" {
  description = "Name of the test web app, or null when enable_web_app is false."
  value       = var.enable_web_app ? module.web_app[0].name : null
}

output "web_app_host_name" {
  description = "Default host name of the test web app. It resolves to the private endpoint's IP address from the hub and the spokes. Null when enable_web_app is false."
  value       = var.enable_web_app ? "${module.web_app[0].name}.azurewebsites.net" : null
}
