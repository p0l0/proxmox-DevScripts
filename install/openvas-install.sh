#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Marco Neumann (p0l0)
# License: MIT | https://github.com/community-scripts/DevScripts/raw/main/LICENSE
# Source: https://greenbone.github.io/docs/latest/

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

setup_docker

msg_info "Setting up OpenVAS"
mkdir -p /opt/openvas
curl_with_retry "https://greenbone.github.io/docs/latest/_static/compose.yaml" "/opt/openvas/compose.yaml"
ADMIN_PASS=$(random_password)
cat <<EOF >/opt/openvas/.env
NGINX_HOST=${LOCAL_IP}
OPENVAS_ADMIN_USER=admin
OPENVAS_ADMIN_PASSWORD=${ADMIN_PASS}
EOF
chmod 600 /opt/openvas/.env
cat <<'EOF' >/opt/openvas/compose.override.yaml
services:
  gvm-config:
    environment:
      NGINX_HOST: ${NGINX_HOST}
      NGINX_HTTP_PORT: 80
      NGINX_ACCESS_CONTROL_ALLOW_ORIGIN_HEADER: https://${NGINX_HOST}
  nginx:
    ports: !override
      - 80:80
      - 443:443
EOF
msg_ok "Set up OpenVAS"

msg_info "Pulling OpenVAS Images"
cd /opt/openvas
$STD docker compose pull
msg_ok "Pulled OpenVAS Images"

msg_info "Creating Services"
cat <<EOF >/etc/systemd/system/openvas.service
[Unit]
Description=OpenVAS (Greenbone Community Edition)
Requires=docker.service
After=docker.service network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/openvas
ExecStart=/usr/bin/docker compose up -d --remove-orphans
ExecStop=/usr/bin/docker compose down
TimeoutStartSec=0

[Install]
WantedBy=multi-user.target
EOF
cat <<EOF >/etc/systemd/system/openvas-feed-update.service
[Unit]
Description=OpenVAS Feed Update
Requires=docker.service
After=docker.service openvas.service

[Service]
Type=oneshot
WorkingDirectory=/opt/openvas
ExecStart=/usr/bin/docker compose pull notus-data vulnerability-tests scap-data dfn-cert-data cert-bund-data report-formats data-objects
ExecStart=/usr/bin/docker compose up -d notus-data vulnerability-tests scap-data dfn-cert-data cert-bund-data report-formats data-objects
ExecStartPost=/usr/bin/docker image prune -f
EOF
cat <<EOF >/etc/systemd/system/openvas-feed-update.timer
[Unit]
Description=Daily OpenVAS Feed Update

[Timer]
OnCalendar=daily
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
EOF
systemctl enable -q --now openvas
systemctl enable -q --now openvas-feed-update.timer
msg_ok "Created Services"

msg_info "Setting OpenVAS Admin Password"
for _ in {1..90}; do
  docker compose exec -T -u gvmd gvmd gvmd --get-users 2>/dev/null | grep -qx admin && break
  sleep 10
done
$STD docker compose exec -T -u gvmd gvmd gvmd --user=admin --new-password="${ADMIN_PASS}"
msg_ok "Set OpenVAS Admin Password"

motd_ssh
customize
cleanup_lxc
