#!/usr/bin/env bash
# Healthcheck for edge device

set -euo pipefail

log() {
  echo "[healthcheck] $*"
}

check_service() {
  local svc="$1"
  if ! systemctl is-active --quiet "$svc"; then
    log "Service $svc is NOT active"
    return 1
  fi
  log "Service $svc is active"
}

check_docker_container() {
  local name="$1"
  if ! command -v docker >/dev/null 2>&1; then
    log "Docker not installed"
    return 1
  fi

  if ! docker ps --format '{{.Names}}' | grep -q "^${name}\$"; then
    log "Container ${name} is NOT running"
    return 1
  fi
  log "Container ${name} is running"
}

check_disk_usage() {
  local mountpoint="${1:-/}"
  local max_pct="${2:-90}"

  local used_pct
  used_pct="$(df -P "$mountpoint" | awk 'NR==2 {gsub("%","",$5); print $5}')"
  if [[ -z "$used_pct" ]]; then
    log "Unable to determine disk usage for $mountpoint"
    return 1
  fi

  if (( used_pct > max_pct )); then
    log "Disk usage too high on $mountpoint: ${used_pct}% (limit ${max_pct}%)"
    return 1
  fi

  log "Disk usage OK on $mountpoint: ${used_pct}%"
}

check_vpn() {
  # Simple check: verify we can reach an AWS endpoint over VPN
  local target_host="${VPN_HEALTHCHECK_HOST:-10.0.0.1}"
  local timeout_s="${VPN_HEALTHCHECK_TIMEOUT:-2}"

  if ping -c 1 -W "$timeout_s" "$target_host" >/dev/null 2>&1; then
    log "VPN connectivity to $target_host OK"
  else
    log "VPN connectivity to $target_host FAILED"
    return 1
  fi
}

main() {
  local rc=0

  check_service "docker" || rc=1
  check_service "edge-app.service" || rc=1
  check_docker_container "edge-app" || rc=1
  check_disk_usage "/" 90 || rc=1

  # If VPN is optional in some labs, you can skip this by unsetting VPN_HEALTHCHECK_HOST
  if [[ -n "${VPN_HEALTHCHECK_HOST:-}" ]]; then
    check_vpn || rc=1
  fi

  exit "$rc"
}

main "$@"