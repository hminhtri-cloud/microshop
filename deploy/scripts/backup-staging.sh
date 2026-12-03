#!/usr/bin/env bash
set -euo pipefail

# File backup chứa dữ liệu người dùng: chỉ chủ file được đọc/ghi.
umask 077
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BACKUP_DIR="$ROOT_DIR/.backups"
mkdir -p "$BACKUP_DIR"
BACKUP_FILE="$BACKUP_DIR/mysql-$(date -u +%Y%m%dT%H%M%S)-$$.sql.gz"
TEMP_FILE="$BACKUP_FILE.tmp"
trap 'rm -f "$TEMP_FILE"' EXIT

# Lấy mật khẩu từ container, không ghi mật khẩu ra dòng lệnh trên host.
# --single-transaction giữ snapshot nhất quán cho bảng InnoDB khi app đang chạy.
bash "$ROOT_DIR/deploy/scripts/staging-compose.sh" exec -T mysql sh -c '
  MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysqldump -u root \
    --single-transaction --no-tablespaces --set-gtid-purged=OFF \
    --routines --events --triggers \
    --databases "$MYSQL_DATABASE" product_db order_db
' | gzip > "$TEMP_FILE"

# Chỉ công bố file backup hoàn tất khi dump và nén đều thành công.
gzip -t "$TEMP_FILE"
mv "$TEMP_FILE" "$BACKUP_FILE"
printf 'Đã backup: %s\n' "$BACKUP_FILE"
