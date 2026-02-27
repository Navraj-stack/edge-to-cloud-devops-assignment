#!/usr/bin/env bash
# Firewall rules for edge device
# Adjust VLAN subnets and interfaces to match the site_spec.json for each site.

set -euo pipefail

# Example values - override via environment or edit per site
CAMERA_VLAN_CIDR="${CAMERA_VLAN_CIDR:-192.168.10.0/24}"
MGMT_VLAN_CIDR="${MGMT_VLAN_CIDR:-192.168.20.0/24}"

# Interface that faces the camera VLAN
CAMERA_IFACE="${CAMERA_IFACE:-eth1}"
# Interface that faces the management / uplink network (VPN, Internet, etc.)
UPLINK_IFACE="${UPLINK_IFACE:-eth0}"

# Flush existing rules
iptables -F
iptables -t nat -F
iptables -t mangle -F
iptables -X

# Default policies: DROP inbound and forwarded traffic, allow outbound
iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -P OUTPUT ACCEPT

# 1. Basic safe rules
# Allow loopback
iptables -A INPUT -i lo -j ACCEPT
iptables -A OUTPUT -o lo -j ACCEPT

# Allow established and related traffic
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

# Optional: allow basic ICMP for diagnostics (ping)
iptables -A INPUT -p icmp -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT
iptables -A OUTPUT -p icmp -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT

# 2. RTSP from camera VLAN only (TCP 554 to edge device)
iptables -A INPUT -i "${CAMERA_IFACE}" -p tcp --dport 554 -s "${CAMERA_VLAN_CIDR}" -m conntrack --ctstate NEW -j ACCEPT

# 3. SSH only from management VLAN (port 22)
iptables -A INPUT -i "${UPLINK_IFACE}" -p tcp --dport 22 -s "${MGMT_VLAN_CIDR}" -m conntrack --ctstate NEW -j ACCEPT

# 4. HTTPS outbound (TCP 443) to cloud
# OUTPUT policy is ACCEPT, but we explicitly log and restrict FROM local subnets if needed.
# Here we just document that HTTPS is expected and keep OUTPUT open to avoid breaking updates.
# To lock down further you could restrict destination CIDRs to AWS ranges.

# 5. Camera VLAN isolation
# - Cameras should not reach management or corporate networks directly.
#   We only allow camera VLAN -> edge device RTSP (above).
#   No forwarding FROM camera VLAN to uplink.
iptables -A FORWARD -i "${CAMERA_IFACE}" -s "${CAMERA_VLAN_CIDR}" -j DROP

# 6. NAT for outbound traffic (if cameras or edge need Internet via this box)
#    This is optional and depends on site design.
#iptables -t nat -A POSTROUTING -o "${UPLINK_IFACE}" -s "${CAMERA_VLAN_CIDR}" -j MASQUERADE

echo "Firewall rules applied successfully."