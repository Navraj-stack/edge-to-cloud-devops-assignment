# Postmortem – Edge VPN MTU Incident

## Summary

Several edge sites experienced intermittent connectivity to AWS over a period of hours.  
Customers saw delayed or missing video analytics in dashboards and sporadic errors from the API.  
The issue was traced to an **MTU mismatch on the VPN/uplink interface**, causing packet loss and tunnel flapping.

## Impact

- Affected: ~X customer sites (replace with actual count if known).
- Services:
  - Delayed uploads of video chunks to S3.
  - Increased retries and latency for inference results to SQS/MSK.
  - Occasional dashboard/API timeouts for customers.
- Duration: Approximately N hours between first detection and full mitigation.

## Timeline

- **T0** – First alerts on increased error rate and retries for S3/SQS operations.
- **T0 + 30 min** – On-call engineer investigates application logs; suspects network issues due to scattered timeouts.
- **T0 + 60 min** – VPN logs examined; repeated tunnel reconnects observed.
- **T0 + 90 min** – Network team captures traffic and sees ICMP `Fragmentation needed` messages and dropped large packets.
- **T0 + 3 h** – MTU tests with large pings confirm failure above ~1400 bytes.
- **T0 + 4 h** – MTU on VPN/uplink interface reduced to 1400; tunnels stabilize.
- **T0 + 5 h** – Error rates and retry metrics return to baseline; incident declared mitigated.
- **T0 + 2 days** – Permanent fix rolled out to all environments with standardized MTU settings and documentation updates.

## Root Cause

The VPN/uplink interface on edge devices was configured with an MTU too close to 1500.  
Because IPSec encapsulation and the intermediate provider network reduced the effective path MTU, large packets from the edge devices were fragmented or dropped.  
This led to packet loss, retransmissions, and VPN tunnel flapping.

## Detection

- Detected primarily via:
  - Elevated error/timeout metrics from application services.
  - Increased retry counts on S3/SQS/MSK clients.
- We did **not** have direct alerts on:
  - VPN tunnel flaps.
  - MTU-related packet fragmentation or ICMP `Fragmentation needed` messages.

As a result, diagnosis took longer than ideal.

## Resolution

- Reduced MTU on the VPN/uplink interface to 1400 at affected sites.
- Verified connectivity with:
  - Large pings using `-M do` and increasing sizes.
  - Application-level health checks to S3, SQS, and Kafka.
- Rolled out MTU changes as a standard configuration across all environments.

## What Went Well

- On-call quickly correlated application errors with network instability.
- Packet captures and MTU testing conclusively identified the root cause.
- Change to MTU was low-risk and had immediate positive effect.

## What Didn’t Go Well

- Lack of proactive monitoring for VPN tunnel flapping and MTU issues.
- No clear runbook for “VPN instability + packet loss” scenarios.
- MTU values were not documented as part of the standard site configuration.
- Initial investigation focused on application layer, delaying network diagnosis.

## Action Items

1. **Monitoring & Alerting**
   - Add alerts for:
     - VPN tunnel reconnect rate.
     - Packet loss and retransmission spikes.
   - Track MTU-related ICMP messages in central logging.

2. **Configuration Management**
   - Standardize MTU for all edge VPN/uplink interfaces (e.g. 1400).
   - Store MTU values in infrastructure-as-code (Terraform/Ansible).
   - Validate MTU as part of site onboarding checks.

3. **Runbooks & Testing**
   - Create a runbook for debugging VPN/MTU issues, including:
     - How to run large-packet pings.
     - How to interpret ICMP fragmentation messages.
   - Add integration tests that exercise larger payloads end-to-end.

4. **Documentation & Training**
   - Update network and edge device documentation with recommended MTU.
   - Share a short internal training / brown-bag session covering this incident and lessons learned.