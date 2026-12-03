# MicroShop staging trên EC2

## 1. Luồng triển khai

```text
PR → test + build/quét image (chưa push)
Merge develop/main → test → build + Trivy → push Harbor
EC2 staging → pull đúng commit SHA → chạy Compose → smoke test
```

CI tự push image; bước deploy staging hiện chạy bằng lệnh trên EC2.
Trivy đang ở chế độ báo cáo (`exit-code: "0"`), chưa chặn lỗ hổng HIGH/CRITICAL.
Chỉ deploy khi **cả 4 job publish** đều thành công. Nếu một job lỗi, cùng một tag
có thể mới có một phần image trên Harbor.

## 2. Chuẩn bị EC2 staging

- Staging hiện có được quản lý tại [Terraform staging](../../infrastructure/aws/terraform/README.md).
  Elastic IP hiện tại là `100.50.159.236`; có thể lấy lại bằng `terraform output -raw public_ip`.
- Ubuntu **x86_64**, khuyến nghị 4 GB RAM trở lên, có Docker và Compose >= 2.24.4.
- Dùng EC2 riêng với Harbor. EC2 staging cần truy cập HTTPS tới Harbor.
- Security Group: SSH 22 chỉ từ IP của anh. Bản demo qua SSH tunnel không cần mở 8080.
- Clone repo vào máy, checkout bản code tương ứng với image cần deploy.
- Các lệnh bên dưới chạy ở **root repo trên EC2**, dùng user có quyền Docker.
  Không đổi qua lại giữa Docker thường và `sudo docker` vì thông tin login nằm ở từng user.

Tạo cấu hình riêng trên EC2:

```bash
cp deploy/compose/.env.example .env.staging
chmod 600 .env.staging
nano .env.staging
```

Điền mật khẩu database và hai secret. Có thể tạo từng giá trị bằng:

```bash
openssl rand -hex 32
```

Không đổi mật khẩu trong file khi đã có volume MySQL: thay file không đổi mật khẩu
đã lưu trong database. `.env.staging` được Git bỏ qua.

## 3. Đăng nhập và deploy

Trên Harbor, tạo robot riêng `staging` trong project `microshop`, chỉ có quyền
**Repository Pull**. Dùng đúng tên đầy đủ Harbor hiển thị:

```bash
docker login harbor.hminhtri.cloud --username 'robot$microshop+staging'
```

Nhập secret khi được hỏi. Không dùng robot push của GitHub trên server staging.

Lấy mã commit **40 ký tự** của lần CI push thành công, rồi chạy:

```bash
bash deploy/scripts/deploy-staging.sh <commit-sha-40-ký-tự>
```

Script pull image, chạy Compose, đợi healthcheck và kiểm tra HTTP.
Root `docker-compose.yml` vẫn giữ cách chạy local. File staging chỉ ghi đè
`build`, `image` và port; database, healthcheck và network được dùng lại.

Trong override, `!reset` xóa giá trị cũ, `!override` thay thế toàn bộ danh sách.
Ví dụ `ports: !reset []` đóng port host của backend, không chặn kết nối trong Docker.

## 4. Xem giao diện từ Mac

Trên **Mac**, thay IP bằng IP máy staging, không phải máy Harbor:

```bash
ssh -i ~/.ssh/id_ed25519 -L 18080:127.0.0.1:8080 ubuntu@100.50.159.236
```

Giữ terminal SSH mở rồi truy cập **http://localhost:18080**.
Frontend chỉ bind loopback mặc định. Khi cần URL công khai, cấu hình domain,
HTTPS reverse proxy và Security Group 80/443 trên EC2 staging trước.

## 5. Kiểm tra, log và rollback

Trên EC2:

```bash
bash deploy/scripts/staging-compose.sh ps
bash deploy/scripts/staging-compose.sh logs --tail 100
bash deploy/scripts/smoke-test.sh
```

Sau mỗi lần thành công, script lưu `.staging-current-tag` và `.staging-previous-tag`.
Để rollback, đọc tag trước rồi chạy lại script với tag đó:

```bash
cat .staging-previous-tag
bash deploy/scripts/deploy-staging.sh <tag-cũ>
```

Nếu deploy mới lỗi, xem log và deploy lại tag ở `.staging-current-tag`
(tag của **lần thành công** gần nhất). Không có auto-rollback.
Rollback thay image, **không hoàn tác schema/dữ liệu MySQL**. Nếu release đổi schema
không tương thích, cần phương án phục hồi database riêng. Không dùng `down -v` vì sẽ xóa dữ liệu.

## 6. Backup và phục hồi MySQL

Trước khi cập nhật ứng dụng:

```bash
bash deploy/scripts/backup-staging.sh
```

Backup lưu trong `.backups/`, gồm `auth_db`, `product_db`, `order_db`.
Copy backup ra máy khác để không mất cùng EC2. Script chưa cài lịch tự động.

Để thử phục hồi, dùng database staging/test có thể ghi đè, dừng app trước:

```bash
bash deploy/scripts/staging-compose.sh stop frontend auth-service product-service order-service
```

Chọn đúng file cần phục hồi, kiểm tra file rồi import (thay tên file ví dụ):

```bash
gzip -t .backups/<backup>.sql.gz
set -o pipefail
gzip -dc .backups/<backup>.sql.gz | bash deploy/scripts/staging-compose.sh exec -T mysql sh -c 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -u root'
```

Chỉ sau khi import thành công mới chạy lại bản image phù hợp với backup:

```bash
bash deploy/scripts/deploy-staging.sh <commit-sha-của-bản-backup>
```

## 7. Những bước cần xác nhận trên server thật

- CI push đủ 4 image bằng robot; đăng nhập được bằng robot pull trên staging.
- Deploy, mở giao diện, thử đăng ký/đăng nhập và luồng mua hàng.
- Thử rollback và backup/restore trên dữ liệu demo.
- Cấu hình lịch backup, giám sát dung lượng/healthcheck và cảnh báo.
- Trên máy Harbor: hoàn thiện gia hạn HTTPS, backup Harbor và retention policy.
- Sau khi có quyền SSH staging: nối deploy tự động/CD vào CI.
