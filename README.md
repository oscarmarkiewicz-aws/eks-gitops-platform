# EKS GitOps Platform

A **Node.js** API packaged with **Docker** and deployed to **Kubernetes** with plain manifests and a **Helm** chart. The same chart runs on **Amazon EKS**, built with **Terraform** and deployed from Git by **ArgoCD**.

---

## Parts

Each part has its own documentation.

1. **[Local Kubernetes](docs/01-local.md)**: Docker image, Kubernetes manifests and a Helm chart on a local cluster (Docker Desktop)
2. **[EKS and ArgoCD](docs/02-eks-argocd.md)**: EKS cluster with Terraform, the same Helm chart deployed from Git by ArgoCD, access through an ALB

---

## Repository structure

```text
eks-gitops-platform/
├── app/                    # Node.js API (built-in http module only), tests, Dockerfile
├── k8s/                    # Plain Kubernetes manifests
├── charts/
│   └── app/                # Helm chart for the API
├── environments/
│   ├── local/              # Helm values for the local cluster
│   └── eks/                # Helm values for EKS
├── infra/                  # Terraform: VPC, EKS cluster, ECR repository
├── argocd/                 # ArgoCD Application and IngressClass
├── docs/                   # Documentation per part
│   └── screenshots/
├── .gitignore
├── LICENSE
└── README.md
```

---

## Requirements

| Tool | Version |
| --- | --- |
| Docker Desktop (Kubernetes enabled) | Docker 29.10.2, Kubernetes 1.36.1 |
| kubectl | 1.36.1 |
| Helm | 4.3.3 |
| Terraform | 1.17.3 (AWS provider `~> 6.75`) |
| AWS CLI | 2.34.64 |
| Node.js | 24.14.0 (tests only, the image brings its own runtime) |

---

## Next steps

- HTTPS with an ACM certificate and a custom domain
- CI that builds the image and updates the tag in Git
- ArgoCD Image Updater as an alternative to tag commits from CI
- `prod` environment with its own values and a NAT Gateway per AZ

---

## Related repositories

- [terraform-aws-platform](https://github.com/oscarmarkiewicz-aws/terraform-aws-platform): AWS platform with custom Terraform modules, provides the shared state bucket
- [aws-cicd-pipeline](https://github.com/oscarmarkiewicz-aws/aws-cicd-pipeline): CI/CD pipeline on AWS

---

## License

[MIT](LICENSE)
