# Deployment

Thư mục này chứa manifest và lệnh triển khai ứng dụng theo môi trường.

```text
deploy/
├── compose/       # Compose override và hướng dẫn staging
├── kubernetes/    # Kustomize base và overlays
└── scripts/       # Script kiểm tra/deploy không chứa secret
```

Trạng thái hiện tại:

- `docker-compose.yml` ở root là Compose baseline đang chạy.
- `deploy/compose/` có override staging dùng image từ Harbor và file cấu hình mẫu.
- `deploy/scripts/` có deploy, smoke test, backup và lệnh Compose cho staging.
- Xem [hướng dẫn staging](compose/README.md). Chưa triển khai EC2 staging thực tế/CD tự động.
- `deploy/kubernetes/` có Kustomize local đã thử trên Minikube; các kiểm thử
  runtime còn thiếu được ghi trong [tiến độ local](kubernetes/LOCAL_PROGRESS.md).
  Đây là môi trường riêng, không thay thế EC2 Compose staging.
- AWS provisioning đặt ở `infrastructure/aws/terraform/`, không chạy tự động từ đây.

Xem [Deployment Architecture](../docs/DEPLOYMENT_ARCHITECTURE.md) trước khi thêm resource.
