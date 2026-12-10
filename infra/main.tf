resource "random_string" "random" {
  length  = 4
  lower   = true
  special = false
  numeric = true
}

module "naming" {
  source  = "Azure/naming/azurerm"
  version = "0.4.4"
  suffix  = [local.workload, local.environment, module.locations.short_name, random_string.random.result]
}

module "locations" {
  source  = "azurerm/locations/azure"
  version = "0.2.10"

  location = var.location
}

data "azurerm_client_config" "current" {}

########## Create infrastructure resources ##########

resource "azurerm_resource_group" "ai_lab" {
  name     = module.naming.resource_group.name
  location = var.location

  tags = local.common_tags
}


## Create Storage Account for agent data
resource "azurerm_storage_account" "storage" {
  name                     = module.naming.storage_account.name
  resource_group_name      = azurerm_resource_group.ai_lab.name
  location                 = azurerm_resource_group.ai_lab.location
  account_kind             = "StorageV2"
  account_tier             = "Standard"
  account_replication_type = "ZRS"

  shared_access_key_enabled       = false
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  tags = local.common_tags
}

## Create Azure AI Search for agent indexing
resource "azurerm_search_service" "search" {
  name                = module.naming.search_service.name
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = azurerm_resource_group.ai_lab.location
  sku                 = "free"

  local_authentication_enabled  = false
  public_network_access_enabled = true

  tags = local.common_tags
}

## Create a separate consumption-based Azure AI Search service for serverless experiments
resource "azapi_resource" "search_serverless" {
  type      = "Microsoft.Search/searchServices@2026-11-01"
  name      = "${module.naming.search_service.name}-serverless"
  parent_id = azurerm_resource_group.ai_lab.id
  location  = azurerm_resource_group.ai_lab.location

  body = {
    sku = {
      name = "serverless"
    }
    properties = {
      disableLocalAuth    = true
      publicNetworkAccess = "Enabled"
    }
  }

  tags = local.common_tags
}

## Create Cosmos DB for agent threads
resource "azurerm_cosmosdb_account" "cosmos" {
  name                = module.naming.cosmosdb_account.name
  location            = azurerm_resource_group.ai_lab.location
  resource_group_name = azurerm_resource_group.ai_lab.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  capabilities {
    name = "EnableServerless"
  }
  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = var.location
    failover_priority = 0
  }

  public_network_access_enabled = true
  local_authentication_enabled  = false

  tags = local.common_tags
}

# Create Key Vault for storing secrets and managing access control
resource "azurerm_key_vault" "vault" {
  name                       = module.naming.key_vault.name
  resource_group_name        = azurerm_resource_group.ai_lab.name
  location                   = azurerm_resource_group.ai_lab.location
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = false


  tenant_id = data.azurerm_client_config.current.tenant_id

  tags = local.common_tags
}

# Create User Assigned Identity for AI Foundry Account
resource "azurerm_user_assigned_identity" "ai_foundry" {
  name                = module.naming.user_assigned_identity.name
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = azurerm_resource_group.ai_lab.location

  tags = local.common_tags
}

## Create AI Foundry account
resource "azurerm_cognitive_account" "ai_foundry" {
  name                = local.ai_foundry_account_name
  resource_group_name = azurerm_resource_group.ai_lab.name
  location            = azurerm_resource_group.ai_lab.location
  sku_name            = "S0"
  kind                = "AIServices"

  project_management_enabled    = true
  custom_subdomain_name         = local.ai_foundry_account_name
  public_network_access_enabled = true
  local_auth_enabled            = false

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.ai_foundry.id]
  }

  tags = local.common_tags
}

resource "azurerm_cognitive_account_connection_account_managed_identity" "ai_foundry_key_vault" {
  name                 = "ai-foundry-account-key-vault"
  cognitive_account_id = azurerm_cognitive_account.ai_foundry.id
  category             = "AzureKeyVault"
  target               = azurerm_key_vault.vault.vault_uri

  metadata = {
    ApiType    = "Azure"
    ResourceId = azurerm_key_vault.vault.id
    Location   = azurerm_key_vault.vault.location
  }

  depends_on = [
    azurerm_role_assignment.key_vault_secret_officer
  ]
}

## Create AI Foundry project

resource "azurerm_cognitive_account_project" "ai_foundry_project" {
  name                 = local.ai_project_name
  cognitive_account_id = azurerm_cognitive_account.ai_foundry.id
  location             = azurerm_resource_group.ai_lab.location
  description          = "AI Foundry project for ${local.workload} lab in ${local.environment} with BYOS"
  display_name         = local.ai_project_name
  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags

  depends_on = [azurerm_cognitive_account_connection_account_managed_identity.ai_foundry_key_vault]
}

## Create connection between AI Foundry project and Storage Account
resource "azurerm_cognitive_account_project_connection_entra_id" "ai_foundry_project_storage" {
  name                         = "${local.ai_project_name}-storage"
  cognitive_account_project_id = azurerm_cognitive_account_project.ai_foundry_project.id
  category                     = "AzureStorageAccount"
  target                       = azurerm_storage_account.storage.primary_blob_endpoint

  metadata = {
    ApiType    = "Azure"
    ResourceId = azurerm_storage_account.storage.id
    Location   = azurerm_storage_account.storage.location
  }
}

## Create connection between AI Foundry project and Cosmos DB
resource "azurerm_cognitive_account_project_connection_entra_id" "ai_foundry_project_cosmos" {
  name                         = "${local.ai_project_name}-cosmos"
  cognitive_account_project_id = azurerm_cognitive_account_project.ai_foundry_project.id
  category                     = "CosmosDb"
  target                       = azurerm_cosmosdb_account.cosmos.endpoint

  metadata = {
    ApiType    = "Azure"
    ResourceId = azurerm_cosmosdb_account.cosmos.id
    Location   = azurerm_cosmosdb_account.cosmos.location
  }
}

## Create connection between AI Foundry project and Cognitive Search
resource "azurerm_cognitive_account_project_connection_entra_id" "ai_foundry_project_search" {
  name                         = "${local.ai_project_name}-search"
  cognitive_account_project_id = azurerm_cognitive_account_project.ai_foundry_project.id
  category                     = "CognitiveSearch"
  target                       = azurerm_search_service.search.endpoint

  metadata = {
    ApiType    = "Azure"
    ResourceId = azurerm_search_service.search.id
    Location   = azurerm_search_service.search.location
  }
}

resource "azurerm_cognitive_deployment" "ai_foundry_project_deployment" {
  name                 = local.ai_project_deployment
  cognitive_account_id = azurerm_cognitive_account.ai_foundry.id

  sku {
    name     = "GlobalStandard"
    capacity = 40
  }

  model {
    format  = var.default_model.format
    name    = var.default_model.name
    version = var.default_model.version
  }
}

## Set up capability hosts for agent support
resource "azapi_resource" "account_capability_host" {
  type                      = "Microsoft.CognitiveServices/accounts/capabilityHosts@2025-04-01-preview"
  name                      = "${local.ai_foundry_account_name}-caphost"
  parent_id                 = azurerm_cognitive_account.ai_foundry.id
  schema_validation_enabled = false

  body = {
    properties = {
      capabilityHostKind = "Agents"
    }
  }

  timeouts {
    create = "60m"
  }

  depends_on = [
    azurerm_cognitive_account_project.ai_foundry_project,
    azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_storage,
    azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_search,
    azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_cosmos,
    time_sleep.wait_for_rbac
  ]
}

resource "azapi_resource" "project_capability_host" {
  type                      = "Microsoft.CognitiveServices/accounts/projects/capabilityHosts@2025-04-01-preview"
  name                      = "${local.ai_project_name}-caphost"
  parent_id                 = azurerm_cognitive_account_project.ai_foundry_project.id
  schema_validation_enabled = false

  body = {
    properties = {
      capabilityHostKind       = "Agents"
      storageConnections       = [azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_storage.name]
      vectorStoreConnections   = [azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_search.name]
      threadStorageConnections = [azurerm_cognitive_account_project_connection_entra_id.ai_foundry_project_cosmos.name]
    }
  }

  timeouts {
    create = "60m"
  }

  depends_on = [azapi_resource.account_capability_host]
}
