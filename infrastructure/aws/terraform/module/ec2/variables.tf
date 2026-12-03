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

variable "ami_id" {
  description = "AMI cố định. Nếu bỏ trống, môi trường dev tiếp tục tìm Ubuntu mới nhất."
  type        = string
  default     = null
}

variable "user_data" {
  description = "Script bootstrap không chứa secret, chạy khi EC2 khởi động lần đầu."
  type        = string
  default     = null
}

variable "cpu_credits" {
  description = "standard cho T3 staging để không phát sinh phí CPU credits vượt mức."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tag bổ sung, ví dụ Environment = staging."
  type        = map(string)
  default     = {}
}

variable "root_volume_tags" {
  description = "Giữ tag của ổ đĩa đang có khi import EC2 staging."
  type        = map(string)
  default     = null
}
