variable "admin_cidr" {
  type        = string
  description = "Source IPv4 CIDR allowed to connect over SSH."
  default     = "0.0.0.0/0"
  nullable    = false

  validation {
    condition     = can(cidrnetmask(var.admin_cidr))
    error_message = "admin_cidr must be a valid IPv4 CIDR."
  }
}
