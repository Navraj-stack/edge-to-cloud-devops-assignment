# Incident 2 – Service timeouts due to label + NetworkPolicy issues

## What happened

Clients reported that the Inference API suddenly became unreachable.  
`kubectl get pods` showed healthy pods, but requests to the Service were timing out. `kubectl describe service` showed no endpoints, and NetworkPolicy logs indicated denied connections.

## Root cause

There were **two related misconfigurations**:

1. **Label mismatch**  
   - The Service selector used `app: inference-api`, while the pods had a different label (`app: inference-api-v2`).  
   - As a result, the Service had **zero endpoints**, so traffic had nowhere to go.

2. **NetworkPolicy restrictions**  
   - A NetworkPolicy allowed ingress to `app: inference-api`, but the new pods had different labels.
   - Even when we temporarily fixed the Service selector, the NetworkPolicy still blocked traffic because it did not match the updated labels.

Together, these caused all traffic to the Inference API to be dropped.

## Immediate remediation

- Standardized the labels so that:
  - Pods, Service, HPA, and NetworkPolicy all use `app: inference-api`.
- Updated the Service selector and NetworkPolicy `podSelector` to match the pod labels.
- Confirmed that the Service endpoints were populated and that connections were allowed by the NetworkPolicy.

## Longer-term prevention

- Define labels and selectors in a **single source of truth** (Helm values or Kustomize) to avoid drift.
- Add CI checks or admission policies that:
  - Fail manifests when Services have zero matching pods in the same release.
  - Validate NetworkPolicies against existing pod labels.
- Add monitoring for Services with zero endpoints so we can detect this condition quickly.