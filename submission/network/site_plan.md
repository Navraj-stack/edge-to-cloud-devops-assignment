# Site Network Plan

## VLANs and Subnets

- **Camera VLAN (VLAN 10)**
  - Subnet: `192.168.10.0/24`
  - Devices: IP cameras only
  - Gateway: edge device interface `192.168.10.1`
  - Purpose: Isolated video traffic (RTSP/ONVIF)

- **Management VLAN (VLAN 20)**
  - Subnet: `192.168.20.0/24`
  - Devices: edge device management IP, jump hosts, admin laptops
  - Gateway: customer router / firewall
  - Purpose: SSH access to edge, management tools, VPN termination

- **Corporate / User VLAN (VLAN 30)**
  - Subnet: managed by customer IT
  - The edge device does **not** have an interface in this VLAN.

## Camera Isolation

- Cameras live **only** on VLAN 10.
- VLAN 10 cannot initiate traffic to:
  - Management VLAN 20 (blocked at firewall)
  - Corporate VLAN 30 (blocked at customer firewall)
- Allowed flows:
  - Camera VLAN → edge device (RTSP, ONVIF) on VLAN 10
  - Edge device → AWS over IPSec VPN via management/uplink interface

## Edge Device Placement

- The edge device has:
  - One NIC in Camera VLAN 10 (`192.168.10.1`)
  - One NIC/Uplink in Management VLAN 20 (e.g., `192.168.20.10`)
- All traffic to AWS (S3, SQS, MSK, EKS) goes through:
  - IPSec VPN from the management interface
  - No direct Internet egress from the camera VLAN

## Security Controls

- Firewall default policy:
  - INPUT: DROP
  - FORWARD: DROP
  - OUTPUT: ACCEPT (with future option to restrict to AWS CIDRs)
- Explicit rules:
  - Allow RTSP from Camera VLAN to edge (TCP 554).
  - Allow SSH from Management VLAN only (TCP 22).
  - Allow HTTPS outbound for cloud APIs (TCP 443).
- No direct routing between Camera VLAN and Corporate VLAN.
- Edge device logs firewall events and forwards system logs to central logging (via management VLAN).