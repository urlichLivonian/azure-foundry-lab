resource "random_string" "random" {
  length  = 4
  lower   = true
  special = false
  numeric = true
}

module "naming" {
  source  = "Azure/naming/azurerm"
  version = "0.4.4"
  suffix  = ["ai", "lab", "swc", random_string.random.result]
}

resource "azurerm_resource_group" "ai_lab" {
  name     = module.naming.resource_group.name
  location = var.location
}
