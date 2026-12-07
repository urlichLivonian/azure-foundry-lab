## Create workspace-based Application Insights for project tracing
resource "azurerm_log_analytics_workspace" "log_analytics" {
  name                         = module.naming.log_analytics_workspace.name
  location                     = azurerm_resource_group.ai_lab.location
  resource_group_name          = azurerm_resource_group.ai_lab.name
  sku                          = "PerGB2018"
  retention_in_days            = 30
  local_authentication_enabled = false

  tags = local.common_tags
}

resource "azurerm_application_insights" "ai_foundry_project_app_insights" {
  name                         = module.naming.application_insights.name
  location                     = azurerm_resource_group.ai_lab.location
  resource_group_name          = azurerm_resource_group.ai_lab.name
  workspace_id                 = azurerm_log_analytics_workspace.log_analytics.id
  application_type             = "web"
  local_authentication_enabled = false

  tags = local.common_tags
}

## Trace-based evaluations query Application Insights through the project identity.
resource "azurerm_role_assignment" "application_insights_evaluation_reader" {
  scope                = azurerm_application_insights.ai_foundry_project_app_insights.id
  role_definition_name = "Reader"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}


resource "azurerm_role_assignment" "application_insights_metrics_publisher" {
  scope                = azurerm_application_insights.ai_foundry_project_app_insights.id
  role_definition_name = "Monitoring Metrics Publisher"
  principal_id         = azurerm_cognitive_account_project.ai_foundry_project.identity[0].principal_id
}

## Connect Application Insights to the Foundry project using its managed identity.
resource "azapi_resource" "application_insights_connection" {
  type                      = "Microsoft.CognitiveServices/accounts/projects/connections@2025-06-01"
  name                      = "${azurerm_cognitive_account_project.ai_foundry_project.name}-appinsights"
  parent_id                 = azurerm_cognitive_account_project.ai_foundry_project.id
  schema_validation_enabled = false

  body = {
    properties = {
      category      = "AppInsights"
      target        = azurerm_application_insights.ai_foundry_project_app_insights.id
      authType      = "ProjectManagedIdentity"
      isSharedToAll = false
      metadata = {
        ApiType    = "Azure"
        ResourceId = azurerm_application_insights.ai_foundry_project_app_insights.id
      }
    }
  }

  # Foundry requires the full connection string as routing metadata even with identity-based ingestion.
  sensitive_body = {
    properties = {
      metadata = {
        ApplicationInsightsConnectionString = azurerm_application_insights.ai_foundry_project_app_insights.connection_string
      }
    }
  }

  depends_on = [azurerm_role_assignment.application_insights_metrics_publisher]
}
