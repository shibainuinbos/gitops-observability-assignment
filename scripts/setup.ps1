# setup.ps1
# Setup local KinD cluster, build/load container images, and deploy GitOps & Observability platforms.

$ErrorActionPreference = "Stop"

# 1. Obtain kind.exe (reuse from Assignment 02 if present to save download time)
if (-not (Test-Path "kind.exe")) {
    if (Test-Path "..\kubernetes-assignment\kind.exe") {
        Write-Host "Copying kind.exe from Assignment 02..." -ForegroundColor Green
        Copy-Item "..\kubernetes-assignment\kind.exe" "kind.exe"
    } else {
        Write-Host "Downloading kind.exe..." -ForegroundColor Cyan
        curl.exe -Lo kind.exe https://kind.sigs.k8s.io/dl/v0.22.0/kind-windows-amd64
        Write-Host "Downloaded kind.exe successfully." -ForegroundColor Green
    }
} else {
    Write-Host "kind.exe is already present." -ForegroundColor Green
}

# 2. Check and Create KinD Cluster
$clusters = .\kind.exe get clusters
if ($clusters -contains "local-k8s-cluster") {
    Write-Host "KinD Cluster 'local-k8s-cluster' already exists." -ForegroundColor Yellow
} else {
    Write-Host "Creating KinD Cluster 'local-k8s-cluster'..." -ForegroundColor Cyan
    .\kind.exe create cluster --name local-k8s-cluster --config kind-config.yaml
    Write-Host "KinD Cluster created successfully." -ForegroundColor Green
}

# Set kubectl context
kubectl config use-context kind-local-k8s-cluster

# Apply CoreDNS custom configuration with public DNS upstream forwarders to bypass Docker Desktop DNS timeout issues on Windows host sleep/wake
Write-Host "Applying custom CoreDNS configurations..." -ForegroundColor Cyan
kubectl apply -f .\kubernetes\coredns-custom-cm.yaml
kubectl rollout restart deployment coredns -n kube-system
Write-Host "CoreDNS restarted with public DNS servers." -ForegroundColor Green

# 3. Build Docker Images
Write-Host "Building Docker images..." -ForegroundColor Cyan
docker build -t dukedong/custom-nginx:v1.0.0 ./app-nginx
docker build -t dukedong/node-web-server:v1.0.0 ./app-node
Write-Host "Built Docker images successfully." -ForegroundColor Green

# 4. Load Images into KinD Cluster
Write-Host "Loading Docker images into KinD cluster..." -ForegroundColor Cyan
.\kind.exe load docker-image dukedong/custom-nginx:v1.0.0 --name local-k8s-cluster
.\kind.exe load docker-image dukedong/node-web-server:v1.0.0 --name local-k8s-cluster
Write-Host "Loaded Docker images into KinD cluster." -ForegroundColor Green

# 5. Deploy Nginx Ingress Controller
Write-Host "Deploying Nginx Ingress Controller..." -ForegroundColor Cyan
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
Write-Host "Nginx Ingress Controller applied. Waiting for readiness..." -ForegroundColor Yellow
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=150s
Write-Host "Nginx Ingress Controller is ready." -ForegroundColor Green

# 6. Install Argo CD
Write-Host "Creating 'argocd' namespace..." -ForegroundColor Cyan
kubectl create namespace argocd 2>$null
Write-Host "Deploying Argo CD..." -ForegroundColor Cyan
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml --server-side --force-conflicts
Write-Host "Argo CD applied. Waiting for components to be ready..." -ForegroundColor Yellow
kubectl wait --namespace argocd --for=condition=ready pod --selector=app.kubernetes.io/name=argocd-server --timeout=180s
Write-Host "Argo CD server is ready." -ForegroundColor Green

# 7. Deploy Monitoring (Prometheus & Grafana)
Write-Host "Creating 'monitoring' namespace..." -ForegroundColor Cyan
kubectl create namespace monitoring 2>$null
Write-Host "Deploying Prometheus and Grafana..." -ForegroundColor Cyan
kubectl apply -f monitoring/
Write-Host "Monitoring stack applied. Waiting for components to be ready..." -ForegroundColor Yellow
kubectl wait --namespace monitoring --for=condition=ready pod --selector=app=prometheus --timeout=120s
kubectl wait --namespace monitoring --for=condition=ready pod --selector=app=grafana --timeout=120s
Write-Host "Prometheus and Grafana are ready." -ForegroundColor Green

# 8. Initialize Local Git Repository
if (-not (Test-Path ".git")) {
    Write-Host "Initializing local Git repository..." -ForegroundColor Cyan
    git init
    # Configure git attributes or exclude kind.exe
    if (-not (Test-Path ".gitignore")) {
        New-Item -ItemType File -Path ".gitignore" -Value @"
kind.exe
.git/
.idea/
.vscode/
node_modules/
npm-debug.log
"@
    }
    git add .
    git commit -m "Initial commit of GitOps application and observability resources"
    Write-Host "Git repository initialized and initial commit created." -ForegroundColor Green
}

Write-Host "`nSetup Completed Successfully!" -ForegroundColor Green
Write-Host "==========================================" -ForegroundColor Green
Write-Host "Next steps:" -ForegroundColor Cyan
Write-Host "1. Create a public repository on GitHub named 'gitops-observability-assignment'." -ForegroundColor Cyan
Write-Host "2. Link it and push:" -ForegroundColor Cyan
Write-Host "   git remote add origin https://github.com/shibainuinbos/gitops-observability-assignment.git" -ForegroundColor Cyan
Write-Host "   git branch -M main" -ForegroundColor Cyan
Write-Host "   git push -u origin main" -ForegroundColor Cyan
Write-Host "3. Once pushed, deploy the GitOps Application controller to trigger reconciliation:" -ForegroundColor Cyan
Write-Host "   kubectl apply -f gitops/argocd-app.yaml" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Green
