
output "resource_group_name" {
  description = "Name of the Foundry lab resource group."
  value       = azurerm_resource_group.ai_lab.name
}
