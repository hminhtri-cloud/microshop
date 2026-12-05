# Ma trận kiểm chứng local

| Hạng mục | Kết quả | Giới hạn |
| --- | --- | --- |
| Kubernetes baseline và gateway | Pass trên Minikube; frontend, catalog và chặn API nội bộ/metrics | Không phải EC2 Compose staging |
| Argo GitOps sync/rollback | Pass thay đổi metadata và riêng Pod template frontend | Chưa kiểm thử rollback phiên bản image ứng dụng |
| Pod Product tự phục hồi | Pass: UID mới, Ready và catalog 200 | Một replica local |
| MySQL qua restart Pod | Pass: bản ghi probe còn nguyên, PVC Bound | Backup gzip đã kiểm tra, chưa thử restore hoặc sao lưu ra máy khác |
| Checkout API Kubernetes | Pass tạo đơn, retry key, mock payment, hai seller và tồn kho | Dữ liệu thử giữ lại; UI checkout vẫn khóa |
| Prometheus alerts | Pass hai rule firing rồi inactive | Chỉ alert state local, không cấu hình thông báo bên ngoài |
| Grafana dashboard | Datasource, provision và bốn truy vấn pass qua API | Giao diện/screenshot chưa xác minh; không có CPU/RAM Kubernetes |
| CI/Harbor/Terraform | Trạng thái đã ghi trong `docs/CI_GITOPS_HANDOFF.md` | Không xác nhận EC2/Harbor trực tiếp; develop đã có thêm PR #25 |

Bằng chứng chi tiết, commit và UID nằm trong `LOCAL_PROGRESS.md`. Test SQLite
tách biệt không thay thế bằng chứng Kubernetes/MySQL nêu trên.
