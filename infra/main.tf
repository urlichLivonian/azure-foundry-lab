module "naming" {
  source  = "Azure/naming/azurerm"
  suffix = ["ai", "lab", "swc"]
}