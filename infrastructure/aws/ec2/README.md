# EC2 MicroShop staging

Máy đã được tạo trên AWS, SSH và Docker `hello-world` đã kiểm tra thành công.
Ứng dụng MicroShop chưa được triển khai trên máy này.

| Mục | Giá trị |
| --- | --- |
| Name | `microshop-staging` |
| Instance ID | `i-062032ccc51c732b1` |
| Region / AZ | `us-east-1` / `us-east-1f` |
| OS | Ubuntu 24.04, x86_64 |
| Instance type | `t3.medium`, 2 vCPU, 4 GB RAM |
| Disk | 30 GB gp3, mã hóa, xóa khi terminate instance |
| Public IP lúc tạo | `98.84.28.148` |
| Private IP | `172.31.67.207` |
| Security Group | `microshop-staging-ssh` / `sg-06a2607827aeaca68` |
| Launch template | `microshop-staging` / `lt-0fc10378fe86f9c6d`, version 1 |
| EC2 key pair | `microshop-staging` |
| Docker / Compose lúc cài | `29.10.1` / `v5.8.1` |

## Kết nối từ Mac

```bash
ssh -i ~/.ssh/id_ed25519 ubuntu@98.84.28.148
```

AWS chỉ lưu public key đã import từ Mac. Private key vẫn ở Mac,
không có private key mới cần tải về.

Security Group chỉ mở SSH 22 từ `171.250.164.107/32` (IP Mac lúc tạo).
Nếu đổi mạng, cập nhật nguồn SSH trong Security Group về IP mới của mình.
Chưa mở 80/443/8080. Public IP tự cấp có thể đổi sau khi stop/start.

## Cách cài Docker

`staging-user-data.sh` được truyền vào lúc tạo instance và chạy một lần bằng
cloud-init. File chỉ cài Docker/Git, không chứa mật khẩu hay secret.
Launch template chứa cấu hình máy, mạng và ổ đĩa; user data được truyền riêng lúc launch.

Kiểm tra sau khi SSH:

```bash
cloud-init status
docker info
docker compose version
```

## Bước tiếp theo

1. Bật máy Harbor nếu đang stopped (tại thời điểm tạo staging, Harbor đang tắt).
2. Đưa thay đổi CI lên GitHub và kiểm tra push đủ 4 image MicroShop lên Harbor.
3. Đưa repo lên staging, tạo `.env.staging`, đăng nhập Harbor bằng robot pull.
4. Deploy theo [hướng dẫn staging](../../../deploy/compose/README.md).
