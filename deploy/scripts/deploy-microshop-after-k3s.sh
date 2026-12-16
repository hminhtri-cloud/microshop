#!/usr/bin/env bash
set -Eeuo pipefail
# Run from the microshop repository root in WSL.
# Existing Terraform infrastructure, K3s, updated inventory and SSH tunnel are prerequisites.
if [[ -z ${SERVER_IP:-} ]]; then
  read -rp "New K3s server public IP: " SERVER_IP
fi
[[ $SERVER_IP =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid IPv4 address"; exit 1; }
HARBOR_HOST=${HARBOR_HOST:-harbor.$SERVER_IP.sslip.io}
APP_HOST=${APP_HOST:-shop.$SERVER_IP.sslip.io}
CERT_DIR=${CERT_DIR:-$HOME/microshop-certs}
export KUBECONFIG=${KUBECONFIG:-$HOME/.kube/microshop-dev.yaml}
APP_CERT=$CERT_DIR/shop.crt
APP_KEY=$CERT_DIR/shop.key
INVENTORY=$PWD/infrastructure/aws/ansible/inventory.ini
CA_PLAYBOOK="$PWD/infrastructure/aws/ansible/playbooks/configure-harbor-ca.yml"
ask() { local answer; read -rp "$1 [y/N]: " answer; [[ $answer == [yY] ]]; }
[[ -f deploy/scripts/deploy-k3s-dev.sh && -f deploy/scripts/publish-harbor.sh ]] || { echo 'Run from microshop repository root'; exit 1; }
for cmd in kubectl docker git curl openssl python3 ansible-playbook; do
  command -v "$cmd" >/dev/null || {
    echo "Missing required command: $cmd"
    exit 1
  }
done
# Reuse the local CA, but issue new certificates for the new hostnames.
umask 077
mkdir -p "$CERT_DIR"
if [[ ! -f $CERT_DIR/ca.crt && ! -f $CERT_DIR/ca.key ]]; then
  openssl req -x509 -newkey rsa:3072 -nodes -days 3650 -subj '/CN=Microshop Local CA' -keyout "$CERT_DIR/ca.key" -out "$CERT_DIR/ca.crt"
fi
[[ -f $CERT_DIR/ca.crt && -f $CERT_DIR/ca.key ]] || { echo 'CA certificate or key missing'; exit 1; }
for name in harbor shop; do
  host="$name.$SERVER_IP.sslip.io"
  if ! openssl x509 -in "$CERT_DIR/$name.crt" -noout -checkhost "$host" 2>/dev/null | grep -q 'does match'; then
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$host" -keyout "$CERT_DIR/$name.key" -out "$CERT_DIR/$name.csr"
    openssl x509 -req -in "$CERT_DIR/$name.csr" -CA "$CERT_DIR/ca.crt" -CAkey "$CERT_DIR/ca.key" -CAcreateserial -days 365 -extfile <(printf 'subjectAltName=DNS:%s\nextendedKeyUsage=serverAuth\n' "$host") -out "$CERT_DIR/$name.crt"
  fi
done
kubectl get nodes
kubectl wait --for=condition=Ready nodes --all --timeout=180s
if ! kubectl -n harbor get deployment harbor-core >/dev/null 2>&1 || ask 'Reinstall/upgrade existing Harbor?'; then
  bash infrastructure/aws/harbor/install.sh "$HARBOR_HOST" "$CERT_DIR/harbor.crt" "$CERT_DIR/harbor.key"
fi
# CA configuration on all nodes: use the repository playbook with its documented variables.
# New nodes need the CA installed before pulling images.
# Automatically configure Harbor CA on all K3s nodes.
echo "Configuring Harbor CA on all K3s nodes..."

ansible-playbook \
  -i "$INVENTORY" \
  "$CA_PLAYBOOK" \
  -e "harbor_host=$HARBOR_HOST" \
  -e "harbor_ca_source=$CERT_DIR/ca.crt"

# Wait for Kubernetes API after K3s restarts.
echo "Waiting for Kubernetes API..."

for attempt in {1..30}; do
  if kubectl get --raw='/readyz' --request-timeout=10s >/dev/null 2>&1; then
    break
  fi
  sleep 5
done

# Verify API and node readiness.
kubectl get --raw='/readyz' --request-timeout=30s
kubectl wait --for=condition=Ready nodes --all --timeout=180s
kubectl get nodes -o wide

echo "Harbor CA configured successfully."

ask 'CA trusted by Docker Desktop?' || exit 1
kubectl -n harbor get pods
curl --fail --show-error --cacert "$CERT_DIR/ca.crt" "https://$HARBOR_HOST/api/v2.0/health"
echo
echo "Open https://$HARBOR_HOST and create private project microshop."
echo 'Create publisher (Pull + Push) and puller (Pull) robot accounts.'
ask 'Harbor project and robot accounts ready?' || exit 1
if ! ask 'Reuse an image already published to this Harbor?'; then
  docker info >/dev/null
  docker login "$HARBOR_HOST"
  for f in infrastructure/docker/Dockerfile.bundle infrastructure/docker/Dockerfile.bundle.dockerignore; do
    git cat-file -e "HEAD:$f" || { echo "Commit $f first (review staged files; do not commit secrets)."; exit 1; }
  done
  git status --short
  echo 'Only committed HEAD is built; uncommitted changes are excluded.'
  ask 'Build committed HEAD?' || exit 1
  IMAGE="$HARBOR_HOST/microshop/microshop:$(git rev-parse HEAD)"
  if ! bash deploy/scripts/publish-harbor.sh "$HARBOR_HOST" HEAD; then
    docker image inspect "$IMAGE" >/dev/null || exit 1
    ask 'Publish failed; retry pushing existing local image?' || exit 1
    docker push "$IMAGE"
  fi
else
  read -rp 'Existing Harbor image tag: ' tag
  [[ -n $tag ]] || exit 1
  IMAGE="$HARBOR_HOST/microshop/microshop:${tag}"
fi
printf 'Deploy image: %s\n' "$IMAGE"
(
  set -euo pipefail
  umask 077
  bootstrap_dir=$(mktemp -d)
  trap 'rm -rf -- "$bootstrap_dir"' EXIT
  kubectl create namespace microshop --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n microshop create secret tls microshop-tls --cert="$APP_CERT" --key="$APP_KEY" --dry-run=client -o yaml | kubectl apply --server-side -f -
  if [[ -z $(kubectl -n microshop get secret mysql-root --ignore-not-found -o name) ]]; then
    printf 'MYSQL_ROOT_PASSWORD=%s\n' "$(openssl rand -hex 32)" > "$bootstrap_dir/root.env"
    kubectl -n microshop create secret generic mysql-root --from-env-file="$bootstrap_dir/root.env"
  fi
  if [[ -z $(kubectl -n microshop get secret microshop-runtime --ignore-not-found -o name) ]]; then
    printf '%s=%s\n' MYSQL_PASSWORD "$(openssl rand -hex 32)" JWT_SECRET "$(openssl rand -hex 32)" INTERNAL_SERVICE_TOKEN "$(openssl rand -hex 32)" > "$bootstrap_dir/runtime.env"
    kubectl -n microshop create secret generic microshop-runtime --from-env-file="$bootstrap_dir/runtime.env"
  fi
  if [[ -z $(kubectl -n microshop get secret harbor-pull --ignore-not-found -o name) ]] || ask 'Replace existing Harbor pull secret?'; then
    read -rp 'Harbor pull robot username: ' pull_robot
    python3 - "$HARBOR_HOST" "$pull_robot" "$bootstrap_dir/pull.json" <<'PY'
import base64, getpass, json, sys
host, username, path = sys.argv[1:]
token = getpass.getpass('Harbor pull robot token: ')
if not username or not token:
    raise SystemExit('Username and token required')
auth = base64.b64encode(f'{username}:{token}'.encode()).decode()
with open(path, 'w', encoding='utf-8') as output:
    json.dump({'auths': {host: {'auth': auth}}}, output)
PY
    kubectl -n microshop create secret generic harbor-pull --type=kubernetes.io/dockerconfigjson --from-file=".dockerconfigjson=$bootstrap_dir/pull.json" --dry-run=client -o yaml | kubectl apply --server-side -f -
  fi
)
kubectl -n microshop get secrets
bash deploy/scripts/deploy-k3s-dev.sh "$IMAGE" "$APP_HOST"
kubectl -n microshop get pods,svc,ingress,pvc -o wide
curl --fail --show-error --cacert "$CERT_DIR/ca.crt" "https://$APP_HOST/"
echo
curl --fail --show-error --cacert "$CERT_DIR/ca.crt" "https://$APP_HOST/api/products"
echo
printf 'Open https://%s/ and test registration, login, cart and checkout.\n' "$APP_HOST"
