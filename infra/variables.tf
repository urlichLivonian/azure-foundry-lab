variable "location" {
  description = "Azure region for the Foundry lab resource group."
  type        = string
  default     = "swedencentral"
}

variable "default_model" {
  description = "Default model for AI Foundry deployments."
  type = object({
    name    = string
    version = string
    format  = string
  })
  default = {
    name    = "gpt-4.1"
    version = "2025-04-14"
    format  = "OpenAI"
  }
}
