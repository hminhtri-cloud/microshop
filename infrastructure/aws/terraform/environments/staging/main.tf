locals {
  tags = {
    Project     = "MicroShop"
    Environment = "staging"
  }
}

# Chỉ đọc subnet/VPC hiện có. Terraform không sở hữu hay xóa mạng dùng chung.
data "aws_subnet" "existing" {
  id = var.subnet_id
}

resource "aws_key_pair" "staging" {
  key_name   = "microshop-staging"
  public_key = file(pathexpand(var.ssh_public_key_path))
  tags       = local.tags

  # AWS provider không đọc lại public_key khi import. Giữ key đang dùng,
  # không tạo lại key chỉ vì thuộc tính này thiếu trong state được import.
  lifecycle {
    ignore_changes = [public_key]
  }
}

# Staging dùng SSH tunnel, nên chỉ mở SSH từ IP của người quản trị.
resource "aws_security_group" "staging" {
  name        = "microshop-staging-ssh"
  description = "MicroShop staging SSH from developer IP only"
  vpc_id      = data.aws_subnet.existing.vpc_id
  tags        = merge(local.tags, { Name = "microshop-staging-ssh" })
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.staging.id
  description       = "Developer Mac public IP"
  cidr_ipv4         = var.admin_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "outbound" {
  security_group_id = aws_security_group.staging.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Dùng lại module EC2 của bạn, nhưng chỉ quản lý một máy Compose staging.
module "ec2" {
  source            = "../../module/ec2"
  node_names        = ["microshop-staging"]
  instance_type     = "t3.medium"
  ami_id            = var.ami_id
  disk_size         = 30
  project_name      = "MicroShop"
  tags              = local.tags
  subnet_id         = data.aws_subnet.existing.id
  security_group_id = aws_security_group.staging.id
  key_name          = aws_key_pair.staging.key_name
  cpu_credits       = "standard"
  user_data         = file("${path.module}/../../../ec2/staging-user-data.sh")
  root_volume_tags  = merge(local.tags, { Name = "microshop-staging-data" })
}

# IP cố định để SSH tunnel không bị sai IP sau khi stop/start EC2.
resource "aws_eip" "staging" {
  domain = "vpc"
  tags   = merge(local.tags, { Name = "microshop-staging" })
}

resource "aws_eip_association" "staging" {
  allocation_id = aws_eip.staging.id
  instance_id   = module.ec2.instance_ids["microshop-staging"]
}
