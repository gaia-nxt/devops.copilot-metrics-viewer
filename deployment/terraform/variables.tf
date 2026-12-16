variable "subscription_id" {
  type        = string
  description = "Azure subscription id"

  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.subscription_id))
    error_message = "subscription_id must be a valid UUID."
  }
}

variable "resource_group_location" {
  type        = string
  description = "Location for all resources."
}

variable "location_suffix" {
  type        = string
  description = "location-suffix"
}

variable "environment" {
  type        = string
  description = "The name of the environment"

  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "environment must be one of: production, staging, development."
  }
}
