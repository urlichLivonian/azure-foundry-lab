resource "azurerm_log_analytics_workspace" "this" {
  name                         = var.workspace_name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  sku                          = "PerGB2018"
  retention_in_days            = var.retention_in_days
  local_authentication_enabled = false
  tags                         = var.tags
}

resource "azurerm_application_insights" "this" {
  name                         = var.application_insights_name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  application_type             = "web"
  workspace_id                 = azurerm_log_analytics_workspace.this.id
  local_authentication_enabled = false
  tags                         = var.tags
}

data "azurerm_monitor_diagnostic_categories" "target" {
  for_each = var.diagnostic_targets

  resource_id = each.value.resource_id
}

resource "azurerm_monitor_diagnostic_setting" "target" {
  for_each = var.diagnostic_targets

  name                       = "diag-${each.key}"
  target_resource_id         = each.value.resource_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  dynamic "enabled_log" {
    for_each = each.value.log_categories

    content {
      category = enabled_log.value
    }
  }

  lifecycle {
    precondition {
      condition = length(setsubtract(
        each.value.log_categories,
        toset(data.azurerm_monitor_diagnostic_categories.target[each.key].log_category_types)
      )) == 0
      error_message = "A requested diagnostic log category is not supported by the target resource."
    }
  }
}
