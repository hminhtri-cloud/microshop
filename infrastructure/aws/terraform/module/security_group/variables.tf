variable "name" {
  type    = string
  default = "k3s-demo"
}
variable "vpc_id" {
  type = string
}
variable "admin_cidr" {
  type        = string
  description = "Source IPv4 CIDR allowed to connect over SSH."
}
