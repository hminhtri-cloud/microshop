#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://127.0.0.1:8080}"
BASE_URL="${BASE_URL%/}"

# --fail khiến HTTP 4xx/5xx làm script dừng thay vì báo thành công giả.
for path in / /api/ready; do
  printf 'Kiểm tra %s%s\n' "$BASE_URL" "$path"
  curl --fail --silent --show-error \
    --connect-timeout 5 --max-time 15 \
    --retry 3 --retry-connrefused \
    --output /dev/null "$BASE_URL$path"
done
printf 'Smoke test thành công.\n'
