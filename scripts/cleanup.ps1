# cleanup.ps1
# Removes the local KinD cluster and associated temporary resources.

$ErrorActionPreference = "Continue"

Write-Host "Cleaning up Assignment 03 resources..." -ForegroundColor Cyan

if (Test-Path "kind.exe") {
    Write-Host "Deleting KinD cluster 'local-k8s-cluster'..." -ForegroundColor Cyan
    .\kind.exe delete cluster --name local-k8s-cluster
    Write-Host "Cluster deleted successfully." -ForegroundColor Green
} else {
    Write-Host "kind.exe not found in current folder. Trying globally..." -ForegroundColor Yellow
    kind delete cluster --name local-k8s-cluster
}

# Remove temporary data folder
if (Test-Path "C:\tmp\k8s-data") {
    Write-Host "Removing temporary persistent storage directory (C:\tmp\k8s-data)..." -ForegroundColor Cyan
    Remove-Item -Recururse -Force "C:\tmp\k8s-data" -ErrorAction SilentlyContinue
    Write-Host "Persistent storage directory removed." -ForegroundColor Green
}

# Verify cleanup
Write-Host "`nVerifying active KinD clusters..." -ForegroundColor Cyan
if (Test-Path "kind.exe") {
    $clusters = .\kind.exe get clusters
} else {
    $clusters = kind get clusters
}

if ($clusters -contains "local-k8s-cluster") {
    Write-Host "WARNING: Cluster 'local-k8s-cluster' still exists!" -ForegroundColor Red
} else {
    Write-Host "Cleanup verified. No active 'local-k8s-cluster' found." -ForegroundColor Green
}
