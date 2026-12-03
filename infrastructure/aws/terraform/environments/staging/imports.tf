# Nhận quản lý tài nguyên ĐANG CHẠY, không tạo EC2/SG/key pair trùng.
# Các ID này thuộc staging hiện tại, không phải secret.
# Nếu dựng môi trường hoàn toàn mới, bỏ file import này trước khi plan.
import {
  to = module.ec2.aws_instance.this["microshop-staging"]
  id = "i-062032ccc51c732b1"
}

import {
  to = aws_security_group.staging
  id = "sg-06a2607827aeaca68"
}

import {
  to = aws_vpc_security_group_ingress_rule.ssh
  id = "sgr-04ea063e463c489e6"
}

import {
  to = aws_vpc_security_group_egress_rule.outbound
  id = "sgr-070e5e43d4427785c"
}

import {
  to = aws_key_pair.staging
  id = "microshop-staging"
}

# Elastic IP đã tạo trong lần tích hợp Terraform đầu tiên.
# Ghi lại ID để có thể nhận quản lý lại nếu cần phục hồi state.
import {
  to = aws_eip.staging
  id = "eipalloc-092a78d41651dba0a"
}

import {
  to = aws_eip_association.staging
  id = "eipassoc-0204d92134e1ee20c"
}
