# CSE644 Cloud Computing & Cloud Management: Assignment 03
## GitOps and Application Observability

**Student Name:** Cunzheng Dong  
**GitHub Username:** shibainuinbos  
**Docker Hub Username:** dukedong  
**Repository Link:** [https://github.com/shibainuinbos/gitops-observability-assignment](https://github.com/shibainuinbos/gitops-observability-assignment)

---

## 🏛️ Architecture and Component Design

This project implements an observable, GitOps-managed containerized application stack running inside a local **KinD (Kubernetes-in-Docker)** cluster. The architecture leverages declared desired state in Git, reconciled by **Argo CD**, with telemetry collected by **Prometheus** and visualized in **Grafana**.

```
                           +---------------------------------------+
                           |           Git Repository              |
                           |  (Authoritative State of Cluster)     |
                           +-------------------+-------------------+
                                               |
                                               | (Webhook / Poll)
                                               v
+----------------------------------------------------------------------------------+
| KinD Cluster                                                                     |
|                                                                                  |
|                      +------------------------+                                  |
|                      |  Argo CD Controller    |                                  |
|                      |  (Drift Reconciliation)|                                  |
|                      +-----------+------------+                                  |
|                                  |                                               |
|                                  | (Syncs State)                                 |
|                                  v                                               |
|  +----------------------------------------------------------------------------+  |
|  | default namespace                                                          |  |
|  |                                                                            |  |
|  |                +------------------------------------+                      |  |
|  |                |        NGINX Ingress Controller    |                      |  |
|  |                +---------+-----------------+--------+                      |  |
|  |                          | (Port 80)       | (/api)                        |  |
|  |                          v                 v                               |  |
|  |                +-------------------+    +----------------------+           |  |
|  |                |   Nginx Frontend  |    |     Node.js API      |           |  |
|  |                |   (Static Site)   |    |    (Custom Metrics)  |           |  |
|  |                +---------+---------+    +----------+-----------+           |  |
|  |                          ^                         ^                       |  |
|  |                          | (Proxies to Port 80)    |                       |  |
|  |                 +--------+-------+                 |                       |  |
|  |                 | HAProxy Proxy  |                 |                       |  |
|  |                 +----------------+                 |                       |  |
|  |                                                    |                       |  |
|  +----------------------------------------------------+-----------------------+  |
|                                                       |                          |
|  +----------------------------------------------------+-----------------------+  |
|  | monitoring namespace                               |                          |
|  |                                                    | (Scrapes /metrics)       |
|  |                     +------------------------+     |                          |
|  |                     |  Prometheus Collector  |<----+                          |
|  |                     +-----------+------------+                                 |
|  |                                 |                                             |
|  |                                 | (Data Source)                               |
|  |                                 v                                             |
|  |                     +------------------------+                                |
|  |                     |   Grafana Dashboard    |                                |
|  |                     +------------------------+                                |
|  |                                                                               |
|  +----------------------------------------------------------------------------+  |
+----------------------------------------------------------------------------------+
```

### 1. Application Components
*   **Custom Nginx Frontend (`app-nginx`):** Serves a high-availability custom webpage designed with Outfit Google typography and dark-mode aesthetics.
*   **Custom Node.js Backend (`app-node`):** A lightweight API server running on port `8888` that processes API verification requests, tracks request status, parses environment configs, and exposes a raw `/metrics` endpoint.
*   **HAProxy Load Balancer (`haproxy`):** Configured as an internal proxy to route frontend traffic utilizing DNS service discovery.
*   **Ingress Controller (NGINX):** Maps `local-k8s.web` to the frontend and backend services.

### 2. Management & Observability Platform
*   **Argo CD:** Continuously polls Git for the desired state, compares it with the running cluster resources, and automatically corrects drift.
*   **Prometheus:** A lightweight time-series database configured to scrape metrics from annotated Pods inside the cluster.
*   **Grafana:** Automatically provisioned with a Prometheus data source and prebuilt dashboard visualizing system and application performance.

---

## 🛠️ Prerequisites

*   **Docker Desktop:** Required to run KinD nodes.
*   **Kubectl CLI:** Installed on the host machine.
*   **PowerShell:** Used to execute management scripts.
*   **Git:** Required to manage repository state.

---

## 🚀 Setup, Deployment, and Validation

### Step 1: Provision Cluster & Platform
Run the setup script inside a PowerShell terminal:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1
```
This script downloads `kind.exe`, provisions the cluster, builds/loads the images, installs the Ingress Controller, installs Argo CD, and provisions Prometheus and Grafana.

### Step 2: Push to GitHub Repository
Create a repository on GitHub named `gitops-observability-assignment` and push this codebase:
```bash
git remote add origin https://github.com/shibainuinbos/gitops-observability-assignment.git
git branch -M main
git push -u origin main
```

### Step 3: Enable GitOps Sync
Apply the Argo CD Application configuration:
```bash
kubectl apply -f gitops/argocd-app.yaml
```
Argo CD will pull the manifests from your GitHub repository and deploy the application stack in the `default` namespace.

### Step 4: Validate Access
*   **Nginx Frontend:** Access at `http://127.0.0.1/` (pass header `Host: local-k8s.web` or add `127.0.0.1 local-k8s.web` to hosts file).
*   **Node.js Backend:** Access at `http://127.0.0.1/api` (header `Host: local-k8s.web`).
*   **Prometheus Metrics:** View metrics at `http://127.0.0.1/metrics`.

---

## 🔄 GitOps Workflow, Failure, and Recovery

### 1. Git-Driven Change
To modify the application configuration:
1. Update `kubernetes/config-secrets/app-configmap.yaml` in Git (e.g., change `GREETING_MESSAGE`).
2. Commit and push:
   ```bash
   git add kubernetes/config-secrets/app-configmap.yaml
   git commit -m "Update greeting message"
   git push origin main
   ```
3. Argo CD detects the commit and performs an automated rollout.

### 2. Drift Detection and Reconciliation
If a manual out-of-band change is made directly in the cluster:
*   Example: Running `kubectl scale deployment nginx-deployment --replicas=5`.
*   **Reconciliation:** Argo CD compares the cluster state (5 replicas) with the Git desired state (2 replicas) and scales it back down to 2 automatically within seconds (due to `selfHeal: true`).

### 3. Controlled Failure and Git-Based Recovery
To demonstrate diagnostic workflow and self-healing:
1. Introduce a failure by modifying the container image tag in `kubernetes/node-deployment.yaml` to a non-existent tag like `dukedong/node-web-server:v9.9.9`.
2. Commit and push:
   ```bash
   git add kubernetes/node-deployment.yaml
   git commit -m "Introduce failing image tag"
   git push origin main
   ```
3. **Diagnosis:** 
   *   Argo CD will show the application status as `Degraded` or `OutOfSync` with an `ErrImagePull` error.
   *   Run `kubectl get pods` to see `ImagePullBackOff`.
   *   Run `kubectl describe pod` to view events showing that registry pull failed.
4. **Recovery:**
   *   Do **NOT** apply any manual fix to the cluster.
   *   Revert the tag back to `v1.0.0` in Git, commit, and push.
   *   Argo CD reconciles the cluster back to a `Healthy` state automatically.

---

## 📊 Observability Approach

### 1. Instrumentation Strategy
To prevent bloated resource usage in a small cluster, the Node.js application (`server.js`) utilizes raw Javascript to export metrics to `/metrics` rather than pulling heavy dependency libraries.

Exposed custom metrics:
*   `http_requests_total{method, path, status}`: Tracks total request counts.
*   `http_request_duration_ms_sum` / `http_request_duration_ms_count`: Tracks latency.
*   `api_key_checks_total{status}`: Tracks validation requests against the new Gemini API Key (`valid` vs `invalid`).
*   `process_uptime_seconds`: Reports server health.
*   `process_memory_usage_bytes`: Tracks memory heap footprint.

### 2. Dashboard Visualization
Grafana is preconfigured via ConfigMaps to import a rich custom dashboard displaying:
*   **Request rates** by HTTP path.
*   **Request latency** trends over time.
*   **Security telemetry:** count of valid vs invalid API key uses.
*   **HTTP Response distributions** (200, 401, 404).
*   **Node.js System Performance:** memory usage and application uptime.

To populate telemetry, run the request simulation script:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\generate-traffic.ps1
```

Accessing the Dashboards:
```bash
# Forward Grafana port
kubectl port-forward -n monitoring svc/grafana-service 3000:3000
# Open browser to http://localhost:3000 (auto-login admin mode enabled)
```

---

## 💡 Technical Decisions and Limitations

1.  **Lightweight Prometheus/Grafana Deployment:** Standard helm deployments (like kube-prometheus-stack) require over 2GB of RAM. We deployed a lightweight YAML deployment mapping only the necessary scraping rules, consuming under 200MB of RAM.
2.  **No-Dependency Exporter:** Raw Node.js text formatting was written for `/metrics` instead of installing the `prom-client` library. This eliminates NPM install dependencies and maintains a zero-network configuration during building.
3.  **Local vs Public Git Repositories:** For Argo CD to sync properly in a local KinD cluster, it requires an HTTPS-reachable Git server. By hosting configurations on a public GitHub repository, we satisfy the requirement for remote authoritative state.

---

## 🧹 Cleanup and Verification

Remove all resources from the system:
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\cleanup.ps1
```
This script deletes the KinD cluster, completely cleaning up the containers, ingress settings, persistent volumes, and resets the configuration contexts.
To verify, run:
```bash
kind get clusters
```
It should return zero clusters.
