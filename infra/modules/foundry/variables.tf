variable "name" {
  description = "Name of the Microsoft Foundry Account."
  type        = string
}

variable "project_name" {
  description = "Name of the first Microsoft Foundry Project."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Foundry Account."
  type        = string
}

variable "location" {
  description = "Azure region for the Foundry Account and Project."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Foundry resources."
  type        = map(string)
}
