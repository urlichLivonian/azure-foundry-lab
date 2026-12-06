variable "name" {
  description = "Name of the Storage Account."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Storage Account."
  type        = string
}

variable "location" {
  description = "Azure region for the Storage Account."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Storage Account."
  type        = map(string)
}
