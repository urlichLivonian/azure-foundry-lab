variable "tenant_id" {
  description = "Azure tenant ID."
  type        = string
}

variable "subscription_id" {
  description = "Azure subscription ID to deploy into."
  type        = string
}

variable "tf_resource_group_name" {
  description = "Resource group name for the Terraform backend."
  type        = string
}

variable "tf_storage_account_name" {
  description = "Storage account name for the Terraform backend."
  type        = string
}

