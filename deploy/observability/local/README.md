# Observability local gọn nhẹ

Overlay này chỉ dùng Prometheus `v3.16.0` và Grafana `13.3.0` một replica,
không dùng kube-prometheus-stack. Prometheus giữ dữ liệu trong `emptyDir` tối đa
512 MiB, retention 6 giờ; dừng hoặc tạo lại Pod sẽ mất metrics nhưng không ảnh
hưởng MySQL/PVC ứng dụng.

Grafana local dùng một replica, request 128 MiB RAM, limit 512 MiB và `emptyDir`
512 MiB. Startup probe cho phép tối đa 5 phút khởi tạo; rollout chỉ chạy một
Pod tại một thời điểm. `GF_PLUGINS_PREINSTALL_DISABLED=true` ngăn tải các plugin
gợi ý không cần thiết; Prometheus datasource tích hợp vẫn được dùng. Đây là cấu
hình demo local, không phải chính sách quản lý plugin cho production.

Prometheus scrape `/metrics` của `order-service` qua DNS nội bộ. Metrics HTTP
chỉ gắn `method`, route template và status code; không có user ID, order ID,
token hay URL động. Grafana datasource và dashboard được provision từ
ConfigMap, không cần chỉnh tay để dựng lại.

Panel 5xx hiển thị 0 khi target Order đang `up` và chưa có chuỗi 5xx; nếu target
không `up`, nhánh dự phòng không tạo số 0 giả. Panel scrape health cho biết khả
năng thu thập riêng với tỉ lệ lỗi.

## Chuẩn bị Secret Grafana

Secret chỉ tồn tại trong namespace `observability`, không được commit. Đoạn
dưới dùng `RandomNumberGenerator.Create().GetBytes()` tương thích Windows
PowerShell 5.1 và PowerShell mới. Nó kiểm tra cluster/namespace trước, chỉ tạo
Secret khi danh sách Secret được đọc thành công và chưa có `grafana-admin`.
Lệnh không in password; giá trị được truyền cho tiến trình `kubectl`, nên chỉ
thực hiện trên máy local tin cậy.

```powershell
kubectl --context minikube get --raw='/readyz' | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Minikube API chưa sẵn sàng' }
kubectl --context minikube apply -f deploy/observability/local/namespace.yaml
if ($LASTEXITCODE -ne 0) { throw 'Không chuẩn bị được namespace observability' }
$secretNames = @(kubectl --context minikube -n observability get secrets -o name)
if ($LASTEXITCODE -ne 0) { throw 'Không đọc được danh sách Secret; dừng để tránh ghi đè' }
if ($secretNames -notcontains 'secret/grafana-admin') {
  $bytes = New-Object byte[] 24
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  try {
    $rng.GetBytes($bytes)
    $grafanaPassword = [Convert]::ToBase64String($bytes)
    if ($grafanaPassword.Length -ne 32) { throw 'Không tạo được password hợp lệ' }
    kubectl --context minikube -n observability create secret generic grafana-admin `
      --from-literal="admin-password=$grafanaPassword"
    if ($LASTEXITCODE -ne 0) { throw 'Không tạo được Secret Grafana' }
  } finally {
    $rng.Dispose()
    [Array]::Clear($bytes, 0, $bytes.Length)
    $grafanaPassword = $null
  }
} else { Write-Output 'Giữ Secret grafana-admin hiện có' }
```

Khi Secret đã tồn tại, giữ nguyên password để các lần apply sau không thay đổi
credential. Không tạo Secret này trong Git.

## Apply và kiểm tra

```powershell
kubectl kustomize deploy/observability/local
kubectl --context minikube apply -k deploy/observability/local
kubectl --context minikube -n observability rollout status deployment/prometheus --timeout=180s
kubectl --context minikube -n observability rollout status deployment/grafana --timeout=180s
kubectl --context minikube -n observability get deploy,pods,svc
kubectl --context minikube -n observability port-forward service/prometheus 19090:9090
kubectl --context minikube -n observability port-forward service/grafana 13000:3000
```

Prometheus và Grafana chỉ là ClusterIP; không route qua frontend Nginx. Mở
`http://127.0.0.1:19090/targets` để xem target Order Service, và
`http://127.0.0.1:13000` để xem dashboard **MicroShop Order Service**. Dừng
mỗi port-forward bằng `Ctrl+C`.

Không cài metrics-server hay kube-state-metrics trên laptop hiện tại. Vì vậy
dashboard chứng minh request/latency/error/scrape health của Order Service,
nhưng chưa có số liệu pod readiness, restart hoặc CPU/RAM từ Kubernetes.

## Logging local

Order Service ghi log ra standard output của Pod. `services/order-service/app/main.py`
chỉ ghi request ID và loại lỗi trong các nhánh phục hồi; không ghi JWT,
mật khẩu, `INTERNAL_SERVICE_TOKEN` hay request body. Xem log theo service thay
vì triển khai collector nặng trên laptop:

```powershell
kubectl --context minikube -n microshop logs deployment/order-service --tail=200
kubectl --context minikube -n microshop logs deployment/order-service --since=15m
kubectl --context minikube -n microshop get events --sort-by=.lastTimestamp
```

Uvicorn có thể ghi method, public path và status. Không copy log có dữ
liệu người dùng ra ngoài môi trường local. Loki/ELK không được cài cho
overlay này vì chưa có headroom RAM đủ an toàn.

## Cảnh báo local

`prometheus-rules.yaml` có hai rule: `MicroShopOrderServiceUnavailable`
(target scrape `up == 0` trong 1 phút) và `MicroShopOrderHigh5xxRate` (trên
5% trong 2 phút). Chúng xuất hiện trong Prometheus qua `/alerts` hoặc
`/api/v1/alerts`; overlay cố ý không cấu hình Alertmanager nên không gửi
email/chat ra ngoài.

Sau khi Prometheus đã rollout, kiểm tra rule và alert state:

```powershell
kubectl --context minikube -n observability port-forward service/prometheus 19090:9090
Invoke-RestMethod http://127.0.0.1:19090/api/v1/rules
Invoke-RestMethod http://127.0.0.1:19090/api/v1/alerts
```

Thử alert `Unavailable` phải thực hiện qua một commit Git tạm thời
đổi `replicas` của `order-service` thành `0`, đợi hơn 1 phút, kiểm tra
alert, rồi `git revert` commit đó và chờ alert hết. Không dùng
`kubectl scale` vì Argo CD self-heal sẽ đảo drift quá nhanh. Rule 5xx chỉ
được chấp nhận runtime sau khi có request checkout hợp lệ, dữ liệu test
riêng và một lỗi 503 có kiểm soát từ dependency; không được dùng request
chứa token thật hay thay Secret/PVC để tạo lỗi.
