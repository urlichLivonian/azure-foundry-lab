### Permissions for AI Account ###
## Grant AI Foundry account access to Key Vault
resource "azurerm_role_assignment" "key_vault_secret_officer" {
  scope                = azurerm_key_vault.vault.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = azurerm_user_assigned_identity.ai_foundry.principal_id
}

### Permissions for AI Project ###

resource "azurerm_role_assignment" "storage_account_contributor" {
  scope                = azurerm_storage_account.storage.id
  role_definition_name = "Storage Account Contributor"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}


# Grant project access to Storage Data
resource "azurerm_role_assignment" "storage_blob_data_owner" {
  scope                = azurerm_storage_account.storage.id
  role_definition_name = "Storage Blob Data Owner"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}

## Grant project access to AI Search
resource "azurerm_role_assignment" "search_index_data_contributor" {
  scope                = azurerm_search_service.search.id
  role_definition_name = "Search Index Data Contributor"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}

resource "azurerm_role_assignment" "search_service_contributor" {
  scope                = azurerm_search_service.search.id
  role_definition_name = "Search Service Contributor"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}

## Grant project access to Cosmos DB (ARM-level Operator role)
resource "azurerm_role_assignment" "cosmos_db_operator" {
  scope                = azurerm_cosmosdb_account.cosmos.id
  role_definition_name = "Cosmos DB Operator"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}

## The Cosmos SDK reads account metadata at / before using the project database.
resource "azurerm_cosmosdb_sql_role_definition" "cosmos_account_metadata_reader" {
  name                = "Foundry project account metadata reader"
  resource_group_name = azurerm_resource_group.ai_lab.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  assignable_scopes   = [azurerm_cosmosdb_account.cosmos.id]

  permissions {
    data_actions = ["Microsoft.DocumentDB/databaseAccounts/readMetadata"]
  }
}

## Assign Cosmos DB account metadata reader role to the project principal
resource "azurerm_cosmosdb_sql_role_assignment" "cosmos_account_metadata_reader" {
  resource_group_name = azurerm_resource_group.ai_lab.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  role_definition_id  = azurerm_cosmosdb_sql_role_definition.cosmos_account_metadata_reader.id
  principal_id        = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
  scope               = azurerm_cosmosdb_account.cosmos.id
}

## Grant project Cosmos DB data-plane access (after caphost creates enterprise_memory db)
resource "azurerm_cosmosdb_sql_role_assignment" "cosmos_contributor" {
  resource_group_name = azurerm_resource_group.ai_lab.name
  account_name        = azurerm_cosmosdb_account.cosmos.name
  role_definition_id  = "${azurerm_cosmosdb_account.cosmos.id}/sqlRoleDefinitions/00000000-0000-0000-0000-000000000002"
  principal_id        = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
  scope               = "${azurerm_cosmosdb_account.cosmos.id}/dbs/enterprise_memory"

  depends_on = [azapi_resource.project_capability_host]
}

## Wait for role assignments to propagate
resource "time_sleep" "wait_for_rbac" {
  depends_on = [
    azurerm_role_assignment.key_vault_secret_officer,
    azurerm_role_assignment.storage_account_contributor,
    azurerm_role_assignment.storage_blob_data_owner,
    azurerm_role_assignment.search_index_data_contributor,
    azurerm_role_assignment.search_service_contributor,
    azurerm_role_assignment.cosmos_db_operator,
    azurerm_cosmosdb_sql_role_assignment.cosmos_account_metadata_reader
  ]
  create_duration = "60s"
}
