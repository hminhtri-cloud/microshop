# Terraform cho MicroShop

## 1. Hai môi trường trong repo

```text
terraform/
├── module/
│   ├── ec2/              # Module dùng chung, tái sử dụng code ban đầu của nhóm
│   ├── security_group/   # Security Group cho ví dụ k3s
│   └── vpc/              # VPC cho ví dụ k3s
└── environments/
    ├── dev/              # Code ban đầu: 3 máy k3s tại ap-southeast-2
    └── staging/          # MicroShop hiện tại: 1 EC2 Compose tại us-east-1
```

**Dùng `environments/staging` cho đồ án MicroShop hiện tại.**
Môi trường `dev` được giữ lại làm ví dụ k3s, không áp dụng lên staging.
Account AWS Academy hiện tại từ chối truy cập `ap-southeast-2`, nên chỉ validate
cú pháp của dev, không plan/apply dev trong account này.

## 2. Terraform quản lý những gì?

| Thành phần | Cách quản lý |
| --- | --- |
| EC2 `microshop-staging` | Import máy đang chạy, tái sử dụng module EC2 |
| Security Group và hai rule SSH/outbound | Import đúng các tài nguyên đã có |
| SSH key pair | Import public key đã đăng ký; private key vẫn nằm trên Mac |
| Elastic IP và association | Đã tạo và gắn vào staging để cố định IP |
| VPC/subnet | Chỉ đọc subnet hiện có, không tạo/xóa mạng dùng chung |

Harbor vẫn chạy trên EC2 riêng và chưa được Terraform này quản lý.
Terraform không chứa mật khẩu MySQL, JWT secret hoặc secret robot Harbor.
Những giá trị đó vẫn nằm trong `.env.staging` và Docker credentials trên staging.

Phân chia trách nhiệm:

```text
Terraform      → EC2, ổ đĩa, SSH, mạng truy cập và IP cố định
User data      → Cài Docker/Compose khi máy mới khởi động lần đầu
GitHub Actions → Kiểm thử, build, Trivy và push image lên Harbor
Deploy script  → Pull đúng tag và chạy MicroShop bằng Compose
```

## 3. Cấu hình lần đầu trên máy chạy Terraform

Cần Terraform >= 1.5, AWS CLI có phiên đăng nhập hợp lệ và public key tương ứng
với key `microshop-staging`. Trên Mac đã tích hợp, `terraform.tfvars` và state đã có,
không cần copy lại file mẫu.

Nếu thiết lập lại môi trường làm việc:

```bash
cd infrastructure/aws/terraform/environments/staging
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```

Đặt `admin_cidr` thành public IP hiện tại của Mac, kèm `/32`.
Có thể xem IP bằng `curl https://checkip.amazonaws.com`.
AMI/subnet trong file mẫu khớp với staging hiện tại; không đổi AMI tùy tiện
vì đổi AMI có thể khiến Terraform đề xuất thay EC2.

Với AWS Academy, khi Lab hết phiên, cập nhật đủ ba credentials của AWS CLI
trên máy chạy Terraform. Không đưa credentials vào `.tf`, `tfvars` hoặc Git.

## 4. Kiểm tra và áp dụng

Các lệnh sau chạy trong `environments/staging`:

```bash
aws sts get-caller-identity
terraform init
terraform fmt -check
terraform validate
terraform plan -out=staging.tfplan
```

Đọc plan trước khi áp dụng. Sau lần tích hợp đầu tiên, plan bình thường phải là
**No changes**. Nếu chỉ đổi IP Mac, chỉ nên có thay đổi ở rule SSH.
Không áp dụng plan có hành động xóa/thay EC2 hoặc ổ đĩa khi mục tiêu chỉ là import.

```bash
terraform apply staging.tfplan
terraform output
```

Lần tích hợp đã thực hiện: **5 imported, 2 added, 0 changed, 0 destroyed**.
Máy `i-062032ccc51c732b1` và ổ `vol-097c3f330a975678e` được giữ nguyên.
Elastic IP hiện tại: **100.50.159.236**.

`imports.tf` ghi ID của các tài nguyên hiện có. Sau khi có trong state, các import
block không tạo lại chúng. File này dành cho đúng staging/account hiện tại,
không dùng nguyên các ID này để triển khai sang account khác.

Hai xử lý đặc biệt khi import được chú thích ngay trong code:

- Key pair bỏ qua thay đổi `public_key` vì provider không đọc lại trường đó khi
  import. Fingerprint của key đã được đối chiếu với public key trên Mac.
- Module EC2 giữ tham chiếu launch template gốc để import không thay máy;
  AMI, instance type, subnet, SG, metadata và disk vẫn được khai báo rõ.
  Launch template cũ chưa được Terraform này nhận quản lý.

## 5. Truy cập và triển khai ứng dụng

```bash
terraform output -raw ssh_command
terraform output -raw tunnel_command
```

Copy/chạy lệnh tunnel được in ra, giữ terminal mở rồi truy cập
**http://localhost:18080**. Elastic IP cố định khi stop/start, nhưng tunnel
vẫn cần mở lại nếu phiên SSH bị ngắt hoặc Lab dừng máy.

Trên EC2, dùng quy trình hiện có trong [hướng dẫn staging](../../../deploy/compose/README.md):

```bash
bash deploy/scripts/deploy-staging.sh <commit-sha-40-ký-tự>
bash deploy/scripts/staging-compose.sh ps
bash deploy/scripts/smoke-test.sh
```

Terraform không tự clone repo, đăng nhập Harbor hay deploy image; các bước đó
được thực hiện riêng, tránh đưa secret ứng dụng vào user data/state.

## 6. State và làm việc nhóm

Hiện dùng **local state** tại `environments/staging/terraform.tfstate` trên Mac
đã chạy apply. State, file `tfvars` và plan đều được Git bỏ qua; lock file provider
`.terraform.lock.hcl` được đưa vào repo.
Lock file đã có checksum cho Mac ARM và Linux AMD64 để dùng được trên máy anh
và runner GitHub. Khi đổi phiên bản provider, cập nhật ở mỗi environment bằng
`terraform providers lock -platform=darwin_arm64 -platform=linux_amd64`.

- Giữ lại và sao lưu state riêng; chỉ một người chạy apply trên staging này.
- Không để hai thành viên dùng hai state độc lập cùng sửa các tài nguyên này.
- State ghi thông tin hạ tầng, không phải bản backup dữ liệu MySQL.
- Chưa cấu hình remote backend/locking chung. Khi nhiều người cùng vận hành,
  cần chuyển state sang backend dùng chung trước.
- `terraform destroy` sẽ tác động tài nguyên staging và có thể xóa ổ chứa MySQL;
  dùng `stop-instances` để tắt Lab thay vì destroy. Backup database riêng trước
  khi có kế hoạch thay/xóa máy.

## 7. Kiểm tra tự động

Workflow `.github/workflows/terraform.yml` kiểm tra cả dev và staging:

1. `terraform fmt -check`.
2. `terraform init -backend=false -lockfile=readonly`.
3. `terraform validate`.

Workflow không cần AWS credentials, không chạy plan/apply và không thay hạ tầng.
