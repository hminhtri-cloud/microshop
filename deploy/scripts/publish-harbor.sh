#!/usr/bin/env bash
set -euo pipefail

registry=${1:-}
dns_label='[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'
hostname_pattern="^($dns_label\.)+$dns_label$"
if [[ $# -lt 1 || $# -gt 2 || ! "$registry" =~ $hostname_pattern || ${#registry} -gt 253 ]]; then
  printf 'Usage: bash deploy/scripts/publish-harbor.sh harbor.example.com [git-ref]\n' >&2
  exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
repo_dir=$(git -C "$script_dir" rev-parse --show-toplevel)
ref=${2:-HEAD}
revision=$(git -C "$repo_dir" rev-parse --verify --end-of-options "${ref}^{commit}")
recipe=infrastructure/docker/Dockerfile.bundle

if ! git -C "$repo_dir" cat-file -e "$revision:$recipe" 2>/dev/null ||
   ! git -C "$repo_dir" cat-file -e "$revision:$recipe.dockerignore" 2>/dev/null; then
  printf 'The selected Git ref must contain %s and its .dockerignore.\n' "$recipe" >&2
  exit 2
fi

image="$registry/microshop/microshop:$revision"
git -C "$repo_dir" archive --format=tar "$revision" \
  "$recipe" "$recipe.dockerignore" \
  frontend services/auth-service services/product-service services/order-service |
  docker build --platform linux/amd64 --file "$recipe" \
    --label "org.opencontainers.image.revision=$revision" --tag "$image" -
docker push "$image"
printf 'Published %s\n' "$image"
