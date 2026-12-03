#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TAG="${1:-}"

# Mỗi bản phát hành dùng đúng mã commit đầy đủ, không dùng tag latest.
if [[ ! "$TAG" =~ ^[0-9a-f]{40}$ ]]; then
  printf 'Cách dùng: bash deploy/scripts/deploy-staging.sh <commit-sha-40-ký-tự>\n' >&2
  exit 1
fi
export IMAGE_TAG="$TAG"

# Gom các tham số Compose trong một file để không phải lặp lại ở từng lệnh.
compose() {
  bash "$ROOT_DIR/deploy/scripts/staging-compose.sh" "$@"
}

compose config --quiet
# Tải đủ image trước, rồi mới thay container đang chạy. Không xóa volume.
compose pull
compose up --detach --no-build --wait --wait-timeout 180

# Kiểm tra cả frontend và đường proxy từ Nginx tới Auth/database.
bash "$ROOT_DIR/deploy/scripts/smoke-test.sh" http://127.0.0.1:8080

# Chỉ ghi nhận tag khi triển khai và smoke test đều thành công.
if [[ -f "$ROOT_DIR/.staging-current-tag" ]]; then
  IFS= read -r OLD_TAG < "$ROOT_DIR/.staging-current-tag"
  if [[ "$OLD_TAG" != "$TAG" ]]; then
    printf '%s\n' "$OLD_TAG" > "$ROOT_DIR/.staging-previous-tag"
  fi
fi
printf '%s\n' "$TAG" > "$ROOT_DIR/.staging-current-tag"
printf 'Deploy thành công: %s\n' "$TAG"
compose ps
