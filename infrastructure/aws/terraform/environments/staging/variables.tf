variable "aws_region" {
  description = "Region của EC2 staging và Harbor hiện tại."
  type        = string
  default     = "us-east-1"
}

variable "subnet_id" {
  description = "Public subnet đang có, không tạo lại mạng dùng chung."
  type        = string
}

variable "ami_id" {
  description = "Đúng AMI đang dùng trên staging để không thay máy khi import."
  type        = string
}

variable "admin_cidr" {
  description = "Public IPv4 của Mac được SSH, ví dụ 203.0.113.10/32."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "admin_cidr phải là một IPv4 /32, không mở SSH cho toàn Internet."
  }
}

variable "ssh_public_key_path" {
  description = "Đường dẫn PUBLIC key trên máy chạy Terraform; không truyền private key."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}
