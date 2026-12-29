# EKS and ArgoCD

**Amazon EKS** cluster built with **Terraform**, with **ArgoCD** deploying the same Helm chart from this repository. A commit in Git changes the running application, without `kubectl apply` or `helm upgrade`.

---

## What it builds

| # | Resource | Why it matters |
| --- | --- | --- |
| 1 | VPC across 2 AZs | Nodes and pods in private subnets, load balancer in public subnets |
| 2 | NAT Gateway (one) | Outbound internet for the private subnets, one instead of two to keep the test cheap |
| 3 | EKS cluster (Auto Mode) | Managed control plane, nodes and load balancer integration |
| 4 | ECR repository | Private registry for the app image, immutable tags, scan on push |
| 5 | ArgoCD | Compares the cluster with Git and applies the difference |
| 6 | ArgoCD Application | Connects `charts/app` and `environments/eks/values.yaml` to the cluster |
| 7 | Application Load Balancer | Public HTTP entry point, created from the Ingress in the chart |

---

## Architecture

```text
git push → GitHub (private repo) ← ArgoCD on EKS → Helm chart → Deployment (2 pods, private subnets) ← ALB (public subnets) ← Internet; ECR → image
```

---

## How it works

1. `infra/` creates the VPC, the EKS cluster and the ECR repository. State is stored in the shared S3 state bucket under `eks-gitops-platform/eks/terraform.tfstate`.
2. EKS Auto Mode starts nodes when pods need them and creates an ALB for each Ingress with the class from `argocd/ingress-class.yaml`.
3. ArgoCD reads the repository over SSH with a read-only deploy key.
4. The Application uses two sources from the same repository: the chart in `charts/app`, and a `$values` reference to `environments/eks/values.yaml`, which is outside the chart folder.
5. The ECR URL contains the AWS account ID, so Git holds only the placeholder `<ecr-repository-url>`. It is replaced when the Application is applied, as the Helm parameter `image.repository`.
6. ArgoCD polls the repository every few minutes. Automated sync applies new commits, `prune` removes deleted resources and `selfHeal` reverts manual changes.

**Why EKS Auto Mode:** it manages the nodes and includes the load balancer controller, so there is no node group, no AWS Load Balancer Controller and no extra IAM role to install. It adds a fee of about 12% on top of the EC2 price, $0.011 per hour for the `c5a.large` node used here.

---

## Files

```text
infra/
├── versions.tf         # Providers, S3 backend with use_lockfile, default tags
├── variables.tf
├── main.tf             # VPC module, EKS module, ECR repository
└── outputs.tf
argocd/
├── app-eks.yaml        # ArgoCD Application, automated sync
└── ingress-class.yaml  # IngressClass for EKS Auto Mode
environments/eks/
└── values.yaml         # EKS values, changed by commits
charts/app/             # Same chart as in the local part
```

---

## Configuration

**Terraform variables**

| Variable | Value | Description |
| --- | --- | --- |
| `region` | `eu-west-3` | AWS region |
| `name` | `eks-gitops` | Cluster name and prefix for the network |
| `kubernetes_version` | `1.37` | Kubernetes version |
| `azs` | `eu-west-3a`, `eu-west-3b` | Availability Zones |
| `vpc_cidr` | `10.20.0.0/16` | VPC CIDR |
| `admin_cidrs` | No default | CIDRs allowed to reach the Kubernetes API, passed at plan time |

**Helm values**

| Value | EKS value | Description |
| --- | --- | --- |
| `replicaCount` | `2` | Number of pods |
| `image.repository` | Set in the Application | ECR repository URL, not stored in Git |
| `image.tag` | `1.0.0` → `1.1.0` | Image tag, also passed as `APP_VERSION` |
| `message` | `Hello from EKS` → `Hello from GitOps` | Value of `APP_MESSAGE` in the ConfigMap |
| `preStopSleepSeconds` | `20` | Time a stopping pod keeps serving while the ALB deregisters it |
| `ingress.enabled` | `true` | Creates the Ingress and the ALB |

---

## Deployment

#### Part 1 — Infrastructure

**What I did:** Wrote the network, the cluster and the registry in Terraform with the community VPC and EKS modules, and applied a saved plan. My IAM identity gets access through an EKS access entry, and the public API endpoint accepts only my IP address.

| Setting | Value |
|---|---|
| Path | `infra/` |
| Backend | S3, bucket name passed at `init`, `use_lockfile = true` |
| Modules | `terraform-aws-modules/vpc/aws` 6.9.0, `terraform-aws-modules/eks/aws` 21.31.0 |
| Subnets | 2 public, 2 private, tagged for EKS load balancers |
| Default tags | `Project = eks-gitops-platform`, `ManagedBy = terraform` |
| Resources | 50 |
| Apply time | ~9 min, of which 8 min 28 s for the cluster |

![Terraform apply](screenshots/eks-gitops-eks-p1-terraform-apply.png)

#### Part 2 — Cluster and image

**What I did:** Checked the cluster in the console, then built the image locally and pushed both tags to ECR. Auto Mode started one node when the ArgoCD pods were created.

| Setting | Value |
|---|---|
| Kubernetes version | 1.37 |
| Compute | EKS Auto Mode, node pool `general-purpose` |
| Node | 1 × `c5a.large`, private subnet, no public IP |
| Authentication mode | EKS API (access entries) |
| Image | `eks-gitops-app`, tags `1.0.0` and `1.1.0`, `linux/amd64` |

![EKS cluster](screenshots/eks-gitops-eks-p2-cluster.png)

#### Part 3 — ArgoCD and the application

**What I did:** Installed ArgoCD with its official Helm chart, registered the repository with a read-only deploy key and applied the Application. ArgoCD created the namespace, deployed the chart and reported the application as Synced and Healthy.

| Setting | Value |
|---|---|
| Chart | `argo/argo-cd` 10.20.14 (ArgoCD 3.6.7), namespace `argocd` |
| Disabled components | Dex, notifications |
| UI access | `kubectl port-forward` on `localhost` only |
| Repository access | SSH deploy key, read-only |
| Destination | Namespace `eks-gitops`, `CreateNamespace=true` |
| Sync policy | Automated, `prune`, `selfHeal` |

![ArgoCD application](screenshots/eks-gitops-eks-p3-argocd-app.png)

#### Part 4 — GitOps change

**What I did:** Changed the message and the image tag in `environments/eks/values.yaml`, committed and pushed. ArgoCD found the new revision by itself and rolled out the change.

| Setting | Value |
|---|---|
| Commit | `d6d7751`, "Update app message and version on EKS" |
| Changed file | `environments/eks/values.yaml` |
| Pushed / synced | 17:57:41 / 18:00:34 |
| Initiated by | Automated sync policy |

![Git commit](screenshots/eks-gitops-eks-p4-git-commit.png)

![ArgoCD sync](screenshots/eks-gitops-eks-p4-argocd-sync.png)

#### Part 5 — Test through the ALB

**What I did:** Called the ALB before and after the commit. One request during the first rollout returned a 504, because the old pods stopped before the ALB had deregistered them. I added a `preStop` delay to the chart in commit `3d9ac78` and repeated a rolling restart under constant requests, this time without errors. The "after" responses in the screenshot were taken once that fix was deployed.

| Request | Result |
|---|---|
| `GET /health` | 200 `{"status":"ok"}` |
| `GET /` before | version `1.0.0`, message `Hello from EKS` |
| `GET /` after | version `1.1.0`, message `Hello from GitOps` |
| Rolling restart with `preStop` | 115 of 115 requests returned 200 |

![ALB responses](screenshots/eks-gitops-eks-p5-curl-alb.png)

#### Part 6 — Cleanup

**What I did:** Deleted the Application first, so that the ALB was removed by the cluster that created it, then uninstalled ArgoCD and destroyed the infrastructure with a saved destroy plan.

- [x] ArgoCD Application deleted, ALB and target group gone
- [x] ArgoCD uninstalled
- [x] `terraform destroy` in `infra/`: 50 resources, including the ECR repository with its images
- [x] Deploy key deleted from GitHub, local key files deleted
- [x] Checked with the AWS CLI: no EKS cluster, EC2 instance, EBS volume, NAT Gateway, Elastic IP, load balancer, ECR repository or network interface left
- [x] State bucket `tf-platform-state-<account-id>` kept

![Destroy](screenshots/eks-gitops-eks-p6-destroy.png)

---

## Cost estimate

Hourly cost in eu-west-3, on-demand prices:

| Item | Price | Per hour |
| --- | --- | --- |
| EKS control plane | $0.10/h | $0.100 |
| Node `c5a.large` | $0.091/h | $0.091 |
| EKS Auto Mode fee | $0.01092/h | $0.011 |
| NAT Gateway | $0.05/h | $0.050 |
| ALB | $0.02646/h + LCU ($0.0084) | ~$0.035 |
| Public IPv4 × 3 (1 NAT, 2 ALB) | $0.005/h each | $0.015 |
| **Total** | | **~$0.30/h** |

The environment existed for about 30 minutes, from the start of `apply` to the end of `destroy`, which is about $0.15. EBS storage for the node, NAT Gateway data processing ($0.05/GB) and ECR storage were negligible.

---

## Security

- Cluster access through EKS access entries, no `aws-auth` ConfigMap.
- Nodes and pods run in private subnets without public IPs. Only the ALB is public.
- The public Kubernetes API endpoint accepts only the CIDRs passed in `admin_cidrs`.
- The deploy key was read-only, limited to this repository and removed after the test.
- No secrets, keys, account IDs or ARNs in Git. The ECR URL is filled in when the Application is applied.
- The ArgoCD UI was never exposed to the internet, only through `kubectl port-forward`.
- The ALB serves plain HTTP, which is acceptable only for a short test without real data.

---

## Summary

- **EKS with Terraform:** VPC, cluster and registry from one saved plan, with remote state and access entries.
- **EKS Auto Mode:** nodes and the ALB managed by EKS, with no separate node group or load balancer controller.
- **GitOps with ArgoCD:** Git is the source of the running state, and a commit is the only step needed to deploy.
- **One chart, two environments:** the chart from the local part runs on EKS with a different values file.
- **Zero-downtime rollouts:** a 504 found during the test, fixed with a `preStop` delay and checked under load.
