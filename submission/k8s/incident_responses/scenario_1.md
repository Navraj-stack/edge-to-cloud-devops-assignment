# Incident 1 – Inference API pods restarting (OOMKilled)

## What happened

The `inference-api` Deployment started restarting frequently.  
`kubectl get pods` showed many pods in `CrashLoopBackOff`, and `kubectl describe pod` reported **`OOMKilled`** in the last state. Application logs were truncated near the time of crashes.

## Root cause

The container was using significantly more memory than its configured **resource limits**.  
Traffic spiked and each request triggered additional in-memory buffers for model inference. Because the pod’s memory limit was too low, the kernel OOM killer terminated the process, which caused the pod restarts.

## Immediate remediation

- Increased the pod memory **requests/limits** to match the observed peak usage plus headroom.
- Rolled out the updated Deployment using a rolling update and verified that pods stayed stable under load.
- Added more replicas temporarily to reduce per-pod load.

## Longer-term prevention

- Add load tests in CI to validate that the application stays within memory budgets before deploying.
- Set alerts on:
  - Pod **OOMKilled** events.
  - High memory usage (e.g., >80% of limit) for critical workloads.
- Periodically profile memory usage in staging and right-size requests/limits.
- Consider optimizing the model loading / caching strategy so that large objects are shared or reused instead of duplicated per request.