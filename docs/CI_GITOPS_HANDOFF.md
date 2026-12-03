# Handoff CI, registry và GitOps

Trạng thái dưới đây được đối chiếu từ cấu hình Git sau khi tích hợp
`origin/develop` tại `9d8829e`. Cấu hình trong repo không chứng minh workflow,
Harbor hoặc EC2 hiện đang hoạt động; cần kiểm tra kết quả thật riêng.

## Kết quả CI đã đọc ngày 2026-12-03

- [Run của merge PR #23](https://github.com/hminhtri-cloud/microshop/actions/runs/47029194181)
  tại `467ea041a94264421fcf7cf999728f12ab1946ad`: `verify` thành công;
  các bước scan, login và push trong cả bốn job image báo thành công.
- [Run của merge PR #24](https://github.com/hminhtri-cloud/microshop/actions/runs/47087832610)
  tại `9d8829eb493862fa4b4b34d02d6c1dbde5d75042`: `verify` thành công;
  cả bốn job image thất bại tại bước `Log in to Harbor`. Metadata job chưa
  xác định nguyên nhân; không suy luận do password, mạng hay trạng thái server.
- Không truy cập Harbor hoặc EC2 để kiểm tra image, server hoặc deployment thực
  tế. Trivy success vẫn không đồng nghĩa không có lỗ hổng do exit code report-only.

## Luồng đã được cấu hình

- `.github/workflows/ci.yml` chạy kiểm thử khi PR vào hoặc push `develop`/`main`.
  Sau job `verify` thành công trên sự kiện push, job `publish-images` gọi
  `.github/workflows/image-security.yml`.
- Workflow image build bốn service với tag Git SHA, quét Trivy và upload report.
  Trên push được gọi từ CI, cấu hình đăng nhập Harbor rồi tag/push bốn image tới
  `HARBOR_REGISTRY`/`HARBOR_PROJECT`, dùng credential từ GitHub Secrets. PR chỉ
  build/scan, không push. Trivy vẫn có `exit-code: "0"`, nên job xanh không
  chứng minh không có lỗ hổng HIGH/CRITICAL; các lỗi công cụ khác vẫn có thể
  làm job fail.
- Tag SHA cho phép đối chiếu nguồn nhưng chưa chứng minh Harbor ngăn ghi đè
  tag; cần xác nhận chính sách immutable hoặc triển khai theo digest. Việc push
  bốn image là các job riêng: cần xác minh đủ cả bốn thành công trước deploy.
- `deploy/compose/docker-compose.staging.yml` và `deploy/scripts/` mô tả EC2
  staging dùng Compose, pull Harbor thủ công, smoke test và backup. Repo EC2
  ghi nhận SSH/Docker từng được kiểm tra, nhưng lượt tích hợp local này không
  truy cập server và không xác nhận trạng thái hiện tại hoặc deploy ứng dụng.
- `infrastructure/aws/terraform/environments/dev` và các module mô tả VPC,
  security group và EC2 dự kiến cho K3s. Đây là cấu hình Terraform, không phải
  bằng chứng đã provision; không đồng nhất với EC2 Compose staging đã mô tả.
- Argo `deploy/argocd/local/application.yaml` chỉ quản lý Kustomize local
  trên Minikube. Các tag `microshop-*` load thủ công vào node không phải image
  Harbor đã được CI phát hành; chưa có bước cập nhật manifest GitOps từ CI.

## Cần A xác nhận

1. Trạng thái workflow thực tế trên commit merge: cả bốn report/image, biến
   `HARBOR_REGISTRY`, `HARBOR_PROJECT`, secrets và quyền robot CI.
2. Chính sách xử lý HIGH/CRITICAL, tag bất biến/digest, SBOM và signing trước
   khi promote; ai duyệt thay đổi manifest GitOps qua PR.
3. Quy trình xử lý trường hợp chỉ một phần bốn image push thành công.

## Cần B xác nhận

1. Ownership, state và kết quả plan của Terraform; đối chiếu EC2/K3s dự kiến
   với EC2 Compose staging đã có, không tự coi chúng là cùng môi trường.
2. Quyền truy cập staging/Harbor, robot pull, backup/restore và vận hành HTTPS.
3. Đích registry, chính sách giữ image và quy trình promote digest giữa các
   môi trường, trước khi C đề xuất overlay cloud hoặc pipeline GitOps.
