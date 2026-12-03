# EC2 MicroShop staging

Máy đã chạy MicroShop với 5 container healthy. CI đã push đủ 4 image lên Harbor;
luồng đăng nhập, sản phẩm, đặt/hủy đơn, hoàn kho và thanh toán mô phỏng đã kiểm tra.
Terraform đã nhận quản lý máy hiện có và gắn Elastic IP; xem [hướng dẫn Terraform](../terraform/README.md).

| Mục | Giá trị |
| --- | --- |
| Name | `microshop-staging` |
| Instance ID | `i-062032ccc51c732b1` |
| Region / AZ | `us-east-1` / `us-east-1f` |
| OS | Ubuntu 24.04, x86_64 |
| Instance type | `t3.medium`, 2 vCPU, 4 GB RAM |
| Disk | 30 GB gp3, mã hóa, xóa khi terminate instance |
| Elastic IP hiện tại | `100.50.159.236` |
| Private IP | `172.31.67.207` |
| Security Group | `microshop-staging-ssh` / `sg-06a2607827aeaca68` |
| Launch template | `microshop-staging` / `lt-0fc10378fe86f9c6d`, version 1 |
| EC2 key pair | `microshop-staging` |
| Docker / Compose lúc cài | `29.10.1` / `v5.8.1` |

## Kết nối từ Mac

```bash
ssh -i ~/.ssh/id_ed25519 ubuntu@100.50.159.236
```

AWS chỉ lưu public key đã import từ Mac. Private key vẫn ở Mac,
không có private key mới cần tải về.

Security Group chỉ mở SSH 22 từ `171.250.164.107/32` (IP Mac lúc tạo).
Nếu đổi mạng, cập nhật `admin_cidr` trong Terraform rồi plan/apply rule SSH.
Chưa mở 80/443/8080. Elastic IP giữ nguyên sau khi stop/start, nhưng cần mở lại tunnel.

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

## Chạy và kiểm tra ứng dụng

Trên Mac, mở SSH tunnel và giữ terminal chạy:

```bash
ssh -N -i ~/.ssh/id_ed25519 -L 18080:127.0.0.1:8080 ubuntu@100.50.159.236
```

Mở http://localhost:18080. Nếu cần deploy phiên bản mới, bật Harbor và làm theo
[hướng dẫn staging](../../../deploy/compose/README.md).
