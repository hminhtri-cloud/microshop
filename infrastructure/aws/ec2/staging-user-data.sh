#!/usr/bin/env bash
set -euo pipefail

# EC2 chạy file này một lần, bằng root ở lần khởi động đầu tiên.
# Xem lỗi cài đặt: sudo tail -n 100 /var/log/cloud-init-output.log
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl git

# Thêm kho Docker chính thức cho Ubuntu, gồm cả plugin Docker Compose.
install -m 0755 -d /etc/apt/keyrings
curl --fail --silent --show-error https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

cat > /etc/apt/sources.list.d/docker.sources <<'EOF'
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: noble
Components: stable
Architectures: amd64
Signed-By: /etc/apt/keyrings/docker.asc
EOF

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker

# User ubuntu có thể chạy Docker ở phiên SSH mới mà không cần sudo.
usermod -aG docker ubuntu
docker --version
docker compose version
