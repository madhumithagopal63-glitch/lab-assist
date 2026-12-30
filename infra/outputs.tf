output "vm_name" {
  description = "Stable name of the LabAssist VM."
  value       = azurerm_linux_virtual_machine.labassist.name
}

output "vm_public_ip" {
  description = "Public IP address approved for SSH access."
  value       = azurerm_public_ip.labassist.ip_address
}

output "vm_resource_id" {
  description = "Azure resource ID of the LabAssist VM."
  value       = azurerm_linux_virtual_machine.labassist.id
}

output "resource_group_name" {
  description = "Name of the existing LabAssist resource group."
  value       = data.azurerm_resource_group.existing.name
}

output "artifact_storage_account_name" {
  description = "Name of the private LabAssist artifact storage account."
  value       = azurerm_storage_account.labassist.name
}

output "artifact_container_name" {
  description = "Name of the private LabAssist artifact blob container."
  value       = var.artifact_container_name
}
