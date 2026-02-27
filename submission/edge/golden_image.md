# Golden Image Strategy for Edge Devices

## Goals

- Fast and reliable provisioning of new edge devices.
- Consistent baseline across all customer sites.
- Clear separation between **base image** and **site-specific configuration**.
- Safe, predictable patching and rollback.

## Base Image

The base image is built from:

- Ubuntu 22.04 LTS with all security updates applied.
- Docker engine and required GPU drivers (NVIDIA + CUDA).
- Core tooling:
  - `chrony` for NTP
  - `logrotate`
  - `iptables` firewall scripts
  - `python3` + required runtime libraries
- Preloaded application artifacts:
  - Edge Docker image or pull credentials for ECR.
  - `setup.sh` and `healthcheck.sh` in `/opt/edge/`.

The base image is versioned as `edge-base-vX.Y` and stored in a central image repository (e.g., Packer + AMI, or a golden ISO).

## Configuration Layer

Site-specific configuration is applied on top of the base image using:

- A configuration file (e.g., `/etc/edge/site-config.yaml`) that includes:
  - Site ID
  - Camera VLAN / Management VLAN subnets
  - VPN endpoint and credentials
  - S3 bucket and SQS queue names
- A lightweight configuration management tool (cloud-init or Ansible pull) that:
  - Writes the firewall variables (CAMERA_VLAN_CIDR, MGMT_VLAN_CIDR).
  - Installs the correct `edge-app` image/tag for the environment (dev/stage/prod).
  - Registers the device with a central inventory.

## Patching and Upgrades

- **OS and security updates**
  - Applied regularly on a maintenance schedule.
  - Tested first on a staging edge environment.
- **Application updates**
  - Delivered as new container images.
  - Rollout strategy:
    - Canary at one or two low-risk sites.
    - Gradual rollout to the rest of the fleet.
  - Rollback:
    - Keep previous container tag and switch back on failure.
- **Golden image refresh**
  - Periodically rebuild base image (e.g., monthly) with latest packages.
  - Increment version (`edge-base-vX.Y+1`) and update documentation.

## Observability

- `healthcheck.sh` is used by local schedulers or external systems to:
  - Check service health, disk usage, and VPN connectivity.
- Metrics and logs:
  - Forward key metrics (CPU, memory, disk, container restarts) to the central monitoring stack.
  - Use log rotation to keep disk usage bounded.

This approach lets us treat the edge device as an appliance: a well-known base image plus a small, declarative configuration layer that can be recreated or replaced quickly if hardware fails.