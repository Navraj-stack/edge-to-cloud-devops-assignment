# Root Cause Analysis – VPN Instability and Packet Loss

## Summary

Edge devices at several customer sites experienced intermittent connectivity to AWS.  
Symptoms included:
- Frequent VPN tunnel flaps.
- Increased packet loss and retransmissions.
- Timeouts and retries in video uploads to S3 and inference events to SQS.

## Technical Root Cause

The underlying root cause was an **MTU mismatch** between the edge devices and the VPN path to AWS.

- The edge interface and VPN tunnel were configured with an MTU close to 1500 bytes.
- The path between customer sites and AWS enforced a lower effective MTU (due to additional encapsulation overhead from IPSec and intermediate links).
- Large packets leaving the edge device were fragmented or dropped.
- When fragmentation failed (DF bit set), packets were discarded, leading to retransmissions and tunnel instability.

This mismatch caused **packet fragmentation and loss**, which in turn triggered **VPN tunnel flapping**:

- Repeated retransmissions and packet drops caused the VPN appliance to interpret the tunnel as unhealthy.
- The tunnel renegotiated frequently, causing short brownouts and occasional outages.

## Timeline (Example)

- **T0 – Several days before incident**  
  Network changes introduced a lower MTU on the upstream provider link, but edge VPN configurations were not updated.

- **T0 + 0h**  
  Customer sites reported intermittent dashboard errors and delayed analytics. Monitoring showed spikes in S3 and SQS retry metrics.

- **T0 + 1h**  
  CloudWatch and VPN logs showed repeated tunnel reconnects and `IPsec SA deleted` messages. Application logs reported timeouts to S3 and MSK.

- **T0 + 2h**  
  Packet captures revealed repeated `Fragmentation needed` ICMP messages and path MTU discovery failures from edge to AWS.

- **T0 + 3h**  
  Engineers tested large pings with `-M do` (don’t fragment) and found that packets above ~1400 bytes failed consistently, confirming an MTU problem.

- **T0 + 4h**  
  MTU on the VPN/uplink interface was reduced to 1400, and tunnels stabilized immediately. Retries and error rates dropped back to normal.

## Evidence

- VPN logs: frequent disconnect/reconnect cycles aligned with application timeouts.
- ICMP `Fragmentation needed` messages on the path to AWS endpoints.
- Successful connectivity for small packets but failures for larger packets.
- Immediate stabilization after reducing MTU and resuming traffic.

## Conclusion

The incident was caused by an **incorrectly sized MTU on the edge VPN/uplink interface**, which led to packet fragmentation, packet loss, and VPN tunnel flapping. Adjusting the MTU to a safe value (e.g., 1400) restored stability.