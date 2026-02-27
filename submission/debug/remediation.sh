#!/usr/bin/env bash
#
# remediation.sh — Incident remediation script
#
# TASK: Write a script that remediates the issue identified in your root cause analysis.
#
# Requirements:
#   - Fix the immediate issue
#   - Verify the fix worked
#   - Be safe to run (idempotent, with checks before making changes)
#   - Include error handling

#!/usr/bin/env bash
# Remediation script for MTU-related VPN issues.
#
# This script sets a safe MTU on the primary uplink / VPN interface
# to prevent packet fragmentation and tunnel flapping.
#
# Usage:
#   sudo ./remediation.sh [interface] [mtu]
#
# If interface is not provided, the script will attempt to detect the
# default route interface. MTU defaults to 1400 unless overridden.

set -euo pipefail

log() {
  echo "[mtu-remediation] $*" >&2
}

fail() {
  log "ERROR: $*"
  exit 1
}

detect_default_interface() {
  # Try to detect the interface used for the default route.
  local iface
  iface="$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}' || true)"

  if [[ -z "${iface}" ]]; then
    fail "Unable to detect default route interface. Please specify interface explicitly."
  fi

  echo "${iface}"
}

get_current_mtu() {
  local iface="$1"
  ip -o link show dev "${iface}" \
    | awk '{for (i=1;i<=NF;i++) if ($i=="mtu") {print $(i+1); exit}}'
}

set_mtu() {
  local iface="$1"
  local mtu="$2"

  log "Setting MTU on interface ${iface} to ${mtu}..."
  ip link set dev "${iface}" mtu "${mtu}"
  log "MTU updated successfully."
}

main() {
  # Arguments (optional)
  local iface="${1:-}"
  local target_mtu="${2:-}"

  # Environment default for MTU (can be overridden via arg)
  if [[ -z "${target_mtu}" ]]; then
    target_mtu="${TARGET_MTU:-1400}"
  fi

  if [[ -z "${iface}" ]]; then
    iface="$(detect_default_interface)"
    log "No interface specified. Using default route interface: ${iface}"
  else
    log "Using explicitly specified interface: ${iface}"
  fi

  if ! ip link show dev "${iface}" >/dev/null 2>&1; then
    fail "Interface ${iface} does not exist."
  fi

  if [[ "${target_mtu}" -lt 576 ]]; then
    fail "Refusing to set MTU below 576 (value: ${target_mtu})."
  fi

  local current_mtu
  current_mtu="$(get_current_mtu "${iface}")"

  log "Current MTU on ${iface} is ${current_mtu}"

  if [[ "${current_mtu}" -eq "${target_mtu}" ]]; then
    log "MTU already set to ${target_mtu}; no change required."
    exit 0
  fi

  set_mtu "${iface}" "${target_mtu}"

  local new_mtu
  new_mtu="$(get_current_mtu "${iface}")"
  log "Verified MTU on ${iface} is now ${new_mtu}"

  if [[ "${new_mtu}" -ne "${target_mtu}" ]]; then
    fail "MTU verification failed; expected ${target_mtu}, got ${new_mtu}"
  fi

  log "MTU remediation completed successfully."
}

main "$@"