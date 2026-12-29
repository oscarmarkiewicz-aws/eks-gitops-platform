# EKS GitOps Platform

A **Node.js** API packaged with **Docker** and deployed to **Kubernetes** with plain manifests and a **Helm** chart. The same chart is meant for **Amazon EKS** with **ArgoCD**.

---

## Parts

Each part has its own documentation.

1. **[Local Kubernetes](docs/01-local.md)**: Docker image, Kubernetes manifests and a Helm chart on a local cluster (Docker Desktop)

---

## Repository structure

```text
eks-gitops-platform/
├── app/                    # Node.js API (built-in http module only) and tests
├── k8s/                    # Plain Kubernetes manifests
├── charts/
│   └── app/                # Helm chart for the API
├── environments/
│   ├── local/              # Helm values for the local cluster
│   └── eks/                # Helm values for EKS
├── infra/                  # Terraform for the EKS cluster
├── argocd/                 # ArgoCD application definitions
├── docs/                   # Documentation per part
│   └── screenshots/
├── .gitignore
└── README.md
```

---

## Requirements

| Tool | Version |
| --- | --- |
| Docker Desktop (Kubernetes enabled) | Docker 29.10.2, Kubernetes 1.36.1 |
| kubectl | 1.36.1 |
| Helm | 4.3.3 |
| Node.js | 24.14.0 (tests only, the image brings its own runtime) |

---

## Next steps

- EKS cluster with Terraform in `infra/`
- GitOps deployment with ArgoCD from `charts/app`
- CI image build and push to Amazon ECR
