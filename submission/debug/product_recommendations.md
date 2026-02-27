# Product Recommendations – MTU and VPN Resilience

## 1. Improve Network and MTU Observability

### a. MTU and Path Health Checks

- Add an automated **path MTU probe** from each edge device to key AWS endpoints (S3, SQS, MSK, API gateway):
  - Periodic pings with DF bit set and increasing packet sizes.
  - Record the maximum non-fragmenting size and surface it as a metric.
- Expose these MTU measurements in central dashboards so operations can spot sites with unusually low MTU.

### b. VPN Stability Metrics

- Collect and monitor:
  - VPN tunnel up/down events and reconnect counts.
  - Latency and packet loss between edge and AWS.
- Trigger alerts when:
  - Tunnel reconnects exceed a threshold over a time window.
  - Packet loss or latency is above normal for a given site.

## 2. Automated Detection and Self-Healing

### a. Dynamic MTU Adjustment

- Implement a small agent or cron job on edge devices that:
  - Periodically tests path MTU.
  - If sustained failures are detected (e.g., large-packet pings failing for multiple intervals), automatically lowers the interface MTU within a safe range (e.g., 1500 → 1450 → 1400).
- Integrate this logic with configuration management so changes are logged and auditable.

### b. Health-Driven Rollbacks

- Extend CI/CD + deploy tooling (`deploy.py`) to:
  - Roll back changes automatically if:
    - Healthcheck errors spike after deployment.
    - VPN reconnect rate crosses thresholds.
  - Tag deployments with environment + network context, making correlation easier.

## 3. Edge Deployment and Configuration Improvements

- Make **MTU a first-class configuration parameter** in site specs (`site_spec.json`), and ensure:
  - It is validated at provisioning time.
  - It is exported into firewall and interface configuration scripts.
- During site bring-up:
  - Run a standard network validation suite (MTU test, VPN throughput, latency).
  - Block “go-live” if tests fail or MTU needs to be lowered.

## 4. Customer-Facing Reliability Features

- For customer dashboards and APIs:
  - Gracefully degrade when connectivity is impaired:
    - Show “data delayed” indicators rather than generic errors.
    - Buffer non-critical analytics until connectivity stabilizes.
- Provide an internal site health page showing:
  - VPN status, MTU health, packet loss, and recent incidents.
  - This helps customer support quickly answer “is my site healthy?” questions.

## 5. Long-Term Architecture Considerations

- Explore:
  - Using **GRE/IPsec** or other encapsulation schemes with known MTU overhead and documented defaults.
  - Multi-path or redundant VPN endpoints per site to reduce single-link sensitivity.
- Document and standardize:
  - End-to-end MTU budgets for all environments.
  - Recommended firewall and router settings at customer sites.

By adding MTU-aware monitoring, automated path testing, and self-healing behaviors, we significantly reduce the chance that MTU regressions will cause widespread VPN instability or impact video analytics in the future.