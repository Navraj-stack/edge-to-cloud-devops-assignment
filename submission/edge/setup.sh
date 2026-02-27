#!/usr/bin/env bash
# Edge device provisioning script
# Target OS: Ubuntu 22.04 LTS

set -euo pipefail

log() {
  echo "[setup] $*"
}

fail() {
  echo "[setup] ERROR: $*" >&2
  exit 1
}

require_root() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    fail "This script must be run as root (sudo)."
  fi
}

install_docker() {
  log "Installing Docker..."
  apt-get update -y
  apt-get install -y docker.io

  systemctl enable docker
  systemctl start docker

  log "Docker installed and running."
}

configure_ntp() {
  log "Configuring NTP..."
  # Use chrony (preferred on modern Ubuntu) or fallback to ntp
  if ! dpkg -s chrony >/dev/null 2>&1; then
    apt-get install -y chrony
  fi

  systemctl enable chrony
  systemctl restart chrony

  log "NTP (chrony) configured and running."
}

configure_logrotate() {
  log "Configuring log rotation for edge app logs..."

  cat >/etc/logrotate.d/edge-app <<'EOF'
/var/log/edge-app/*.log {
    daily
    rotate 14
    compress
    missingok
    notifempty
    create 0640 root adm
    sharedscripts
    postrotate
        systemctl kill -s HUP edge-app.service 2>/dev/null || true
    endscript
}
EOF

  mkdir -p /var/log/edge-app
  log "Logrotate configuration created."
}

install_edge_app_service() {
  log "Installing edge-app systemd service..."

  # Simple wrapper script that runs the edge container; replace image/tag as needed.
  cat >/usr/local/bin/edge-app.sh <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

IMAGE="${EDGE_APP_IMAGE:-123456789012.dkr.ecr.us-east-1.amazonaws.com/edge-app:latest}"

# Basic health log directory
mkdir -p /var/log/edge-app

/usr/bin/docker run \
  --rm \
  --name edge-app \
  --log-driver json-file \
  --log-opt max-size=10m \
  --log-opt max-file=5 \
  --network host \
  "${IMAGE}"
EOF

  chmod +x /usr/local/bin/edge-app.sh

  cat >/etc/systemd/system/edge-app.service <<'EOF'
[Unit]
Description=Edge Video Analytics Application
After=network-online.target docker.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/edge-app.sh
Restart=always
RestartSec=5
User=root
Group=root
WorkingDirectory=/var/log/edge-app
StandardOutput=append:/var/log/edge-app/edge-app.log
StandardError=append:/var/log/edge-app/edge-app.err

[Install]
WantedBy=multi-user.target
EOF

  systemctl daemon-reload
  systemctl enable edge-app.service
  systemctl restart edge-app.service

  log "edge-app systemd service installed and started."
}

main() {
  require_root
  install_docker
  configure_ntp
  configure_logrotate
  install_edge_app_service
  log "Edge setup completed successfully."
}

main "$@"