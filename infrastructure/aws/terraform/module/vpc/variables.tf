variable "name" {
  type    = string
  default = "k3s-demo"
}
variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}
variable "subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}
variable "availability_zone" {
  type    = string
  default = "ap-southeast-2a"
}
