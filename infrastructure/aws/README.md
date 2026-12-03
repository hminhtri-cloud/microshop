# AWS Infrastructure

## Hiện tại

- Harbor chạy trên EC2 riêng với domain `harbor.hminhtri.cloud`.
- EC2 `microshop-staging` đã tạo, cài Docker/Compose và kiểm tra SSH thành công.
- Xem [thông tin EC2 staging](ec2/README.md) và [hướng dẫn deploy](../../deploy/compose/README.md).
- MicroShop đã deploy lên staging; các backend, frontend và MySQL đã kiểm tra hoạt động.
- [Terraform staging](terraform/README.md) quản lý EC2 hiện có, SSH Security Group,
  key pair và Elastic IP. Harbor vẫn được quản lý riêng.

## Kiến trúc mở rộng dự kiến

Trong thời hạn hai tuần, ưu tiên EC2 + Docker Compose. Các thành phần sau dành cho giai đoạn sau:

- VPC: public subnet cho ALB, private subnet cho EKS/RDS.
- ECR: lưu image bất biến theo git SHA.
- RDS MySQL: database managed, backup và restore test.
- EKS: chạy frontend/Auth/Product/Order stateless workloads.
- ALB + ACM + Route 53: HTTPS và `/api` routing.
- Secrets Manager: JWT, database và service credentials.
- CloudWatch: logs, metrics và alerts.

Terraform state, backend, account ID, private key và secret không được commit. IaC chỉ được thêm sau khi chốt AWS account, region, CIDR, budget và approval flow.
