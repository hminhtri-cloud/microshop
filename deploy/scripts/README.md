# Script staging

Chạy bằng `bash`, không cần `chmod +x`:

| File | Công dụng |
| --- | --- |
| `staging-compose.sh` | Gọi Compose với đúng file cấu hình, env và project staging |
| `deploy-staging.sh <commit-sha>` | Pull image, chạy container, đợi healthcheck, smoke test, lưu tag |
| `smoke-test.sh [base-url]` | Kiểm tra trang chủ và API readiness qua Nginx |
| `backup-staging.sh` | Dump ba database vào `.backups/`, không ghi mật khẩu vào script |

Các script dừng khi gặp lỗi. Deploy không xóa volume và không tự rollback.
Rollback bằng cách chạy lại `deploy-staging.sh` với tag cũ.

Xem [hướng dẫn cài đặt, deploy và phục hồi](../compose/README.md).
