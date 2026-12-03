data "aws_ami" "ubuntu" {
  # Staging truyền AMI cố định để lần plan sau không tự đổi sang máy mới.
  count       = var.ami_id == null ? 1 : 0
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}
resource "aws_instance" "this" {
  for_each                    = toset(var.node_names)
  ami                         = var.ami_id != null ? var.ami_id : data.aws_ami.ubuntu[0].id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  key_name                    = var.key_name
  associate_public_ip_address = true
  user_data                   = var.user_data

  # Yêu cầu IMDSv2; hop limit 2 hỗ trợ workload chạy trong Docker.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  # Chỉ cấu hình CPU credits cho dòng T3; máy k3s không dùng dòng T giữ nguyên.
  dynamic "credit_specification" {
    for_each = var.cpu_credits == null ? [] : [var.cpu_credits]
    content {
      cpu_credits = credit_specification.value
    }
  }
  root_block_device {
    volume_size = var.disk_size
    volume_type = "gp3"
    encrypted   = true
    tags        = var.root_volume_tags
  }
  tags = merge({ Name = each.key, Project = var.project_name }, var.tags)

  # Máy staging cũ được tạo từ launch template. Giữ tham chiếu lịch sử này
  # khi import, còn AMI/type/network/disk vẫn được quản lý ở các thuộc tính trên.
  lifecycle {
    ignore_changes = [launch_template]
  }
}
