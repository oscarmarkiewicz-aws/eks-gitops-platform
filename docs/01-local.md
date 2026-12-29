# Local Kubernetes

Node.js API packaged as a Docker image and deployed to the Kubernetes cluster built into Docker Desktop, first with plain manifests and then with a Helm chart.

---

## What it builds

| # | Resource | Why it matters |
| --- | --- | --- |
| 1 | Docker image `eks-gitops-app` | One immutable artifact for every environment |
| 2 | Namespace `eks-gitops-local` | Everything in one place, removed with one command |
| 3 | ConfigMap | Configuration kept out of the image |
| 4 | Deployment (2 replicas) | Self-healing pods with probes, resource limits and rolling updates |
| 5 | Service (ClusterIP) | One stable address that load-balances across the pods |
| 6 | Helm chart `charts/app` | The same app as a versioned release with upgrade and rollback |

---

## Architecture

```text
docker build → eks-gitops-app:<version> → Deployment (2 pods) ← ConfigMap → Service (ClusterIP) → curl pod in the cluster
```

---

## How it works

1. `docker build` creates the image `eks-gitops-app:<version>` from `app/`. The cluster node keeps its own image store, so the image is loaded into it with `docker save` and `ctr images import`, and no registry is needed.
2. `k8s/` holds plain manifests: Namespace, ConfigMap, Deployment and Service, applied with `kubectl apply`.
3. The Deployment reads `APP_MESSAGE` from the ConfigMap and `APP_VERSION` from an env var, and checks `/health` with readiness and liveness probes.
4. The Service gives the pods one ClusterIP address. A temporary `curl` pod inside the cluster calls it for testing.
5. `charts/app` packages the same resources as a Helm chart. `environments/local/values.yaml` holds the local values, so the chart itself has no environment-specific settings.

---

## Files

```text
app/
├── server.js          # HTTP API: GET /health, GET /
├── server.test.js     # Tests (node:test)
├── package.json
├── Dockerfile        # node:26-alpine, runs as the node user
└── .dockerignore
k8s/
├── namespace.yaml
├── configmap.yaml     # APP_MESSAGE
├── deployment.yaml    # 2 replicas, probes, requests/limits
└── service.yaml       # ClusterIP
charts/app/
├── Chart.yaml
├── values.yaml        # Defaults
└── templates/         # Deployment, Service, ConfigMap, optional Ingress
environments/local/
└── values.yaml        # Local overrides
```

---

## Configuration

**Application (environment variables)**

| Variable | Default | Description |
| --- | --- | --- |
| `APP_VERSION` | `dev` | Version returned by `GET /` |
| `APP_MESSAGE` | `Hello from Kubernetes` | Message returned by `GET /`, set from the ConfigMap |
| `PORT` | `8080` | Port the server listens on |

**Helm values**

| Value | Local value | Description |
| --- | --- | --- |
| `replicaCount` | `2` | Number of pods |
| `image.repository` | `eks-gitops-app` | Image name (local, no registry) |
| `image.tag` | `1.0.0` | Image tag, also passed as `APP_VERSION` |
| `message` | `Hello from Kubernetes` | Value of `APP_MESSAGE` in the ConfigMap |
| `ingress.enabled` | `false` (chart default) | Ingress for EKS, not used locally |

---

## Deployment

#### Part 1 — Docker image

**What I did:** Built the API image and ran it as a container on my machine, then called both endpoints with `curl` to check the response before it goes to Kubernetes.

| Setting | Value |
|---|---|
| Image | `eks-gitops-app:1.0.0` |
| Base image | `node:26-alpine` (Node.js 26 LTS) |
| User | `node` (non-root) |
| Port | `8080` |
| Run | `docker run -p 8080:8080 -e APP_VERSION=1.0.0` |
| Checks | `GET /health` → 200 `{"status":"ok"}`, `GET /` → JSON with version, message and pod |

![Docker run](screenshots/eks-gitops-local-p1-docker-run.png)

#### Part 2 — Kubernetes manifests

**What I did:** Wrote plain manifests for the API and applied them with `kubectl apply`. The Deployment runs two replicas with readiness and liveness probes on `/health` and resource requests and limits, takes `APP_MESSAGE` from a ConfigMap, and the Service load-balances across both pods.

| Setting | Value |
|---|---|
| Path | `k8s/` |
| Namespace | `eks-gitops-local` |
| Replicas | 2 |
| Readiness / liveness probe | HTTP `GET /health` on port `8080` |
| Requests / limits | CPU `50m` / `250m`, memory `64Mi` / `128Mi` |
| ConfigMap | `APP_MESSAGE` |
| Service | ClusterIP, port `80` → `8080` |
| Image pull policy | `IfNotPresent` (local image, no registry) |

![Pods](screenshots/eks-gitops-local-p2-pods.png)

#### Part 3 — Scaling, rolling update and rollback

**What I did:** Scaled the Deployment up and back down, rolled out a new image tag and watched the pods being replaced one by one, then rolled back to the previous revision with `kubectl rollout undo`.

| Setting | Value |
|---|---|
| Scale | `kubectl scale` 2 → 4 → 2 |
| Update | `kubectl set image` to `eks-gitops-app:1.1.0` and `kubectl set env` for `APP_VERSION`, one revision with `rollout pause` / `resume` |
| Strategy | RollingUpdate, `maxSurge: 1`, `maxUnavailable: 0` |
| Status | `kubectl rollout status` |
| Rollback | `kubectl rollout undo`, checked with `kubectl rollout history` |

![Rollout](screenshots/eks-gitops-local-p3-rollout.png)

#### Part 4 — Helm chart

**What I did:** Packaged the same app as a Helm chart in `charts/app` with local values in `environments/local/values.yaml`. Installed the release, upgraded it with a new message and version, then rolled back to the first revision.

| Setting | Value |
|---|---|
| Chart | `charts/app` |
| Values | `environments/local/values.yaml` |
| Release | `eks-gitops-app` |
| Namespace | `eks-gitops-local` |
| Install | `helm install -f environments/local/values.yaml` |
| Upgrade | `helm upgrade` with new `message` and `image.tag` |
| Rollback | `helm rollback` to revision 1, checked with `helm history` |

![Helm history](screenshots/eks-gitops-local-p4-helm-history.png)

#### Part 5 — Access and test

**What I did:** Started a temporary `curl` pod inside the cluster and called the Service eight times. The `pod` field in the response showed that both replicas answered. `kubectl port-forward` was not used here, because it always connects to a single pod.

| Setting | Value |
|---|---|
| Client | `kubectl run` with `curlimages/curl:8.24.0`, removed after the test (`--rm`) |
| Address | `http://eks-gitops-app/` (cluster DNS) |
| Result | 8 responses from 2 different pods |

![App response](screenshots/eks-gitops-local-p5-app-response.png)

#### Cleanup

**What I did:** Removed the Helm release and the namespace, which deletes every resource created in this part.

- [x] `helm uninstall` in `eks-gitops-local`
- [x] `kubectl delete namespace eks-gitops-local`

---

## Cost estimate

0. Everything runs locally in Docker Desktop, no cloud resources are created.

---

## Summary

- **Containers:** a dependency-free Node.js API in one image, configured only through environment variables.
- **Kubernetes basics:** Deployment, Service and ConfigMap written by hand, with probes and resource requests and limits.
- **Release operations:** scaling, rolling updates and rollbacks with `kubectl`.
- **Helm:** the same app as a chart with per-environment values files, installed, upgraded and rolled back as a release.
