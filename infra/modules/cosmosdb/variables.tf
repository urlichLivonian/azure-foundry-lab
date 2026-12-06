variable "name" {
  description = "Name of the Cosmos DB account."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the Cosmos DB account."
  type        = string
}

variable "location" {
  description = "Single Azure region for the Cosmos DB account."
  type        = string
}

variable "tags" {
  description = "Tags applied to the Cosmos DB account."
  type        = map(string)
}
