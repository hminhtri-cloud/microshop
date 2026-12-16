#!/usr/bin/env bash
set -euo pipefail

image=${1:-}
app_host=${2:-}
domain='[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+'
if [[ $# != 2 || ! "$image" =~ ^${domain}/microshop/microshop:[0-9a-f]{40}$ || ! "$app_host" =~ ^${domain}$ ]]; then
  echo "Usage: bash deploy-k3s-dev.sh harbor.example.com/microshop/microshop:<git-sha> shop.example.com" >&2
  exit 2
fi

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
work_dir=$(mktemp -d)
trap 'rm -rf -- "$work_dir"' EXIT

cp -R -- "$script_dir/../kubernetes/overlays/k3s-dev" "$work_dir/workloads"
cat > "$work_dir/kustomization.yaml" <<YAML
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - workloads
images:
  - name: microshop-bundle
    newName: "${image%:*}"
    newTag: "${image##*:}"
patches:
  - target:
      kind: Ingress
      name: microshop
    patch: |-
      - op: replace
        path: /spec/rules/0/host
        value: "$app_host"
      - op: replace
        path: /spec/tls/0/hosts/0
        value: "$app_host"
YAML

kubectl kustomize "$work_dir" > "$work_dir/rendered.yaml"
kubectl -n microshop get secret harbor-pull microshop-runtime mysql-root microshop-tls >/dev/null
kubectl apply -f "$work_dir/rendered.yaml"
kubectl -n microshop rollout status statefulset/mysql --timeout=10m
kubectl -n microshop rollout status \
  deployment/frontend deployment/auth-service deployment/product-service deployment/order-service \
  --timeout=10m
