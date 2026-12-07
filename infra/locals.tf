locals {
  workload                = "ai"
  environment             = "lab"
  ai_foundry_account_name = lower("aif-${local.workload}-${local.environment}-${module.locations.short_name}-${random_string.random.result}")
  ai_project_name         = lower("proj-${local.workload}-${local.environment}-${module.locations.short_name}-${random_string.random.result}")
  ai_project_deployment   = lower("${var.default_model.format}-${var.default_model.name}-${var.default_model.version}")

  common_tags = {
    project     = "azure-foundry-lab"
    environment = local.environment
    managed_by  = "terraform"
  }
}
