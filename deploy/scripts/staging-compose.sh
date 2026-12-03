#!/usr/bin/env bash
set -euo pipefail

# Chốt đường dẫn và tên project để mọi lệnh dùng đúng volume/database staging.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

if [[ ! -f "$ROOT_DIR/.env.staging" ]]; then
  printf 'Chưa có .env.staging. Xem deploy/compose/README.md\n' >&2
  exit 1
fi

# Nếu không truyền tag mới, dùng tag của lần deploy thành công gần nhất.
if [[ -z "${IMAGE_TAG:-}" && -f "$ROOT_DIR/.staging-current-tag" ]]; then
  IFS= read -r IMAGE_TAG < "$ROOT_DIR/.staging-current-tag"
  export IMAGE_TAG
fi

exec docker compose \
  --project-name microshop-staging \
  --env-file "$ROOT_DIR/.env.staging" \
  -f "$ROOT_DIR/docker-compose.yml" \
  -f "$ROOT_DIR/deploy/compose/docker-compose.staging.yml" \
  "$@"
