#!/usr/bin/env bash
set -euo pipefail

harbor_host=${1:-}
if [[ ( $# != 1 && $# != 3 ) || ! "$harbor_host" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]]; then
  echo "Usage: bash install.sh harbor.example.com [fullchain.pem private-key.pem]" >&2
  exit 2
fi

for tool in kubectl helm; do
  if ! command -v "$tool" >/dev/null; then
    echo "Required command not found: $tool" >&2
    exit 1
  fi
done

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
if [[ $# == 3 ]]; then
  if [[ ! -f "$2" || ! -r "$2" || ! -f "$3" || ! -r "$3" ]]; then
    echo "Provide readable files for the TLS certificate and private key." >&2
    exit 2
  fi

  kubectl create namespace harbor --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n harbor create secret tls harbor-tls --cert="$2" --key="$3" \
    --dry-run=client -o yaml | kubectl apply --server-side -f -
else
  kubectl -n harbor get secret harbor-tls >/dev/null
fi

admin_secret=$(kubectl -n harbor get secret harbor-admin --ignore-not-found -o name)
if [[ -z "$admin_secret" ]]; then
  (
    if ! read -rsp 'Harbor admin password: ' admin_password || [[ -z "$admin_password" ]]; then
      printf '\nA Harbor admin password is required.\n' >&2
      exit 2
    fi
    printf '\n'
    umask 077
    admin_file=$(mktemp)
    trap 'rm -f -- "$admin_file"' EXIT
    printf '%s' "$admin_password" > "$admin_file"
    kubectl -n harbor create secret generic harbor-admin \
      --from-file="HARBOR_ADMIN_PASSWORD=$admin_file"
  )
fi

helm upgrade --install harbor harbor \
  --repo https://helm.goharbor.io --version 1.19.4 --namespace harbor \
  --values "$script_dir/values-dev.yaml" \
  --set-string "expose.ingress.hosts.core=$harbor_host" \
  --set-string "externalURL=https://$harbor_host" \
  --wait --timeout 15m
