output "resource_group_name" {
  description = "Name of the resource group that holds the VM."
  value       = module.resource_group.name
}

output "vm_id" {
  description = "Resource ID of the VM, or null when enable_vm is false."
  value       = one(module.virtual_machine[*].resource_id)
}

output "vm_name" {
  description = "Name of the VM resource in Azure, or null when enable_vm is false."
  value       = one(module.virtual_machine[*].name)
}

output "private_ip_address" {
  description = "Private IP address of the VM in the spoke's app subnet, or null when enable_vm is false."
  value       = try(module.virtual_machine[0].network_interfaces["primary"].private_ip_address, null)
}

output "admin_username" {
  description = "Name of the local administrator account, or null when enable_vm is false."
  value       = one(module.virtual_machine[*].admin_username)
}

output "admin_password" {
  description = "Generated password of the local administrator, or null when enable_vm is false. Copy it with terraform output -raw admin_password | Set-Clipboard, so it doesn't show on screen. See README.md."
  value       = one(module.virtual_machine[*].admin_password)
  sensitive   = true
}
