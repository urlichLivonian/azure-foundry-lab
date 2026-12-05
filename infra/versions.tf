terraform {
  required_version = ">= 1.15.0"

  backend "azurerm" {
    tenant_id            = var.tenant_id
    subscription_id      = var.subscription_id
    resource_group_name  = var.tf_resource_group_name
    storage_account_name = var.tf_storage_account_name
    container_name       = "tf-state"
    key                  = "terraform.tfstate"
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
  }
}
