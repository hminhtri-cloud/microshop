# AWS Terraform

Terraform trong `environments/dev` tham chiếu các module `module/vpc`,
`module/security_group` và `module/ec2`. Cấu hình mô tả VPC, subnet công khai,
security group và các EC2 dự kiến cho K3s, đồng thời tạo Ansible inventory.
Đây là cấu hình dự kiến, không chứng minh tài nguyên đã được tạo hay đồng nhất
với EC2 chạy Compose staging trong `infrastructure/aws/ec2/README.md`.

Trước khi sử dụng, B cần xác nhận ownership, tài khoản, state/backend, chi phí,
đầu vào và security group; review `terraform plan` trước `apply`. Không lưu
secrets plaintext trong `tfvars` hay commit state. Chưa có xác nhận remote state
hoặc việc triển khai trong lượt review local này.

Các file trong thư mục này không tự tạo tài nguyên khi được đọc hoặc render
Kustomize. Không chạy Terraform trên AWS chỉ để kiểm tra Kubernetes local.
