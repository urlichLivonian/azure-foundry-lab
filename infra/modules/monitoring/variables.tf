variable "workspace_name" {
  description = "Name of the Log Analytics workspace."
  type        = string
}

variable "application_insights_name" {
  description = "Name of the Application Insights component."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group containing the monitoring resources."
  type        = string
}

variable "location" {
  description = "Azure region for the monitoring resources."
  type        = string
}

variable "retention_in_days" {
  description = "Log Analytics workspace data retention period in days."
  type        = number

  validation {
    condition = (
      var.retention_in_days == floor(var.retention_in_days) &&
      var.retention_in_days >= 30 &&
      var.retention_in_days <= 730
    )
    error_message = "Log Analytics retention must be a whole number between 30 and 730 days."
  }
}

variable "tags" {
  description = "Tags applied to the monitoring resources."
  type        = map(string)
}

variable "diagnostic_targets" {
  description = "Resources and explicitly selected log categories sent to Log Analytics."
  type = map(object({
    resource_id    = string
    log_categories = set(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for target in values(var.diagnostic_targets) : length(target.log_categories) > 0
    ])
    error_message = "Each diagnostic target must select at least one log category."
  }
}
