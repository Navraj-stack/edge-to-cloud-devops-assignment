# Incident 3 – ImagePullBackOff from ECR

## What happened

A new deployment failed during rollout.  
`kubectl get pods` showed pods stuck in `ImagePullBackOff`.  
`kubectl describe pod` events reported `ErrImagePull` and `no basic auth credentials` when pulling from Amazon ECR.

## Root cause

Worker nodes did not have valid credentials or IAM permissions to pull from the ECR repository:

- The node instance role was missing the `AmazonEC2ContainerRegistryReadOnly` policy, **or**
- The cluster was configured to use an `imagePullSecret`, but the secret was not created or referenced correctly in the pod spec.

Because of this, kubelet could not authenticate to ECR and image pulls failed.

## Immediate remediation

- Attached the `AmazonEC2ContainerRegistryReadOnly` policy to the node group IAM role (or updated the IRSA role for the node agent pulling images).
- Verified that ECR pull works from the node using `aws ecr get-login-password` and `docker pull`.
- For namespaces using imagePullSecrets:
  - Created the secret with `aws ecr get-login-password` and `kubectl create secret docker-registry ...`.
  - Referenced it under `imagePullSecrets` in the pod spec.
- Restarted the rollout; pods were able to pull the image successfully.

## Longer-term prevention

- Standardize node roles / IRSA roles with required ECR permissions as part of Terraform or cluster bootstrap.
- Add a pre-deploy check in CI/CD that:
  - Ensures the target ECR repo exists.
  - Ensures the image tag is present before updating the Deployment.
- Enable alerts on repeated `ImagePullBackOff` / `ErrImagePull` events at the namespace level.