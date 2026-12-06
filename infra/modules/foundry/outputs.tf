output "account_id" {
  description = "Resource ID of the Foundry Account."
  value       = azurerm_cognitive_account.this.id
}

output "project_id" {
  description = "Resource ID of the Foundry Project."
  value       = azurerm_cognitive_account_project.this.id
}

output "account_principal_id" {
  description = "Principal ID of the Foundry Account system-assigned identity."
  value       = azurerm_cognitive_account.this.identity[0].principal_id
}

output "project_principal_id" {
  description = "Principal ID of the Foundry Project system-assigned identity."
  value       = azurerm_cognitive_account_project.this.identity[0].principal_id
}
