variable "node_names" {
  type    = list(string)
  default = ["k3s-server", "k3s-worker-1", "k3s-worker-2"]
}
variable "instance_type" {
  type    = string
  default = "c7i-flex.large"
}
variable "subnet_id" {
  type = string
}
variable "security_group_id" {
  type = string
}
variable "key_name" {
  type    = string
  default = "test"
}
variable "disk_size" {
  type    = number
  default = 30
}
variable "project_name" {
  type    = string
  default = "k3s-demo"
}
