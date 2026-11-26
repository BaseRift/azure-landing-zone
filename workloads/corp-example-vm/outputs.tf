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
  description = "Generated password of the local administrator. Read it with terraform output -raw admin_password only when you need it, and don't paste it anywhere."
  value       = module.virtual_machine.admin_password
  sensitive   = true
}
