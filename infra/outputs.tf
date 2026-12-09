
output "resource_group_name" {
  description = "Name of the Foundry lab resource group."
  value       = azurerm_resource_group.ai_lab.name
}

output "storage_account_name" {
  description = "The name of the storage account"
  value       = azurerm_storage_account.storage.name
}

output "search_service_name" {
  description = "The name of the search service"
  value       = azurerm_search_service.search.name
}

output "search_serverless_service_name" {
  description = "The name of the separate serverless Azure AI Search service."
  value       = azapi_resource.search_serverless.name
}

output "cosmos_account_name" {
  description = "The name of the Cosmos DB account"
  value       = azurerm_cosmosdb_account.cosmos.name
}

output "ai_foundry_id" {
  description = "The ID of the AI Foundry account"
  value       = azurerm_cognitive_account.ai_foundry.id
}

output "ai_project_id" {
  description = "The ID of the AI Foundry project"
  value       = azurerm_cognitive_account_project.ai_foundry_project.id
}
