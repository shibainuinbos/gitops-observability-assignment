# generate-traffic.ps1
# Simulates traffic to generate diverse Prometheus metrics in our Node.js app.

$ErrorActionPreference = "Continue"

# Retrieve the secret dynamically from the Kubernetes cluster to avoid committing it to Git
$secretBase64 = kubectl get secret app-secret -o jsonpath='{.data.PROTECTED_VAL}'
$apiKey = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($secretBase64))
$invalidKey = "invalid-key-example-12345"

Write-Host "Sending requests to local-k8s.web via ingress..." -ForegroundColor Cyan

# Loop to generate traffic
for ($i = 1; $i -le 25; $i++) {
    Write-Host "Iteration $i/25:" -ForegroundColor Yellow
    
    # 1. Success request to Root (/)
    try {
        $res = Invoke-WebRequest -Headers @{ Host = "local-k8s.web" } -Uri "http://127.0.0.1/" -UseBasicParsing
        Write-Host "  - GET /: Status $($res.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "  - GET / failed: $_" -ForegroundColor Red
    }

    # 2. Valid API verification
    try {
        $res = Invoke-WebRequest -Headers @{ Host = "local-k8s.web" } -Uri "http://127.0.0.1/api/verify?apiKey=$apiKey" -UseBasicParsing
        Write-Host "  - GET /api/verify (Valid Key): Status $($res.StatusCode)" -ForegroundColor Green
    } catch {
        Write-Host "  - GET /api/verify (Valid Key) failed: $_" -ForegroundColor Red
    }

    # 3. Invalid API verification (50% of the time)
    if ($i % 2 -eq 0) {
        try {
            $res = Invoke-WebRequest -Headers @{ Host = "local-k8s.web" } -Uri "http://127.0.0.1/api/verify?apiKey=$invalidKey" -UseBasicParsing
            Write-Host "  - GET /api/verify (Invalid Key): Status $($res.StatusCode)" -ForegroundColor Red
        } catch {
            # Expected to fail with 401
            Write-Host "  - GET /api/verify (Invalid Key): Status $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
        }
    }

    # 4. Missing API key (25% of the time)
    if ($i % 4 -eq 0) {
        try {
            $res = Invoke-WebRequest -Headers @{ Host = "local-k8s.web" } -Uri "http://127.0.0.1/api/verify" -UseBasicParsing
            Write-Host "  - GET /api/verify (No Key): Status $($res.StatusCode)" -ForegroundColor Red
        } catch {
            # Expected to fail with 400
            Write-Host "  - GET /api/verify (No Key): Status $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
        }
    }

    # 5. Non-existent path (404) (20% of the time)
    if ($i % 5 -eq 0) {
        try {
            $res = Invoke-WebRequest -Headers @{ Host = "local-k8s.web" } -Uri "http://127.0.0.1/api/nonexistent" -UseBasicParsing
            Write-Host "  - GET /api/nonexistent: Status $($res.StatusCode)" -ForegroundColor Red
        } catch {
            Write-Host "  - GET /api/nonexistent: Status $($_.Exception.Response.StatusCode.value__)" -ForegroundColor Red
        }
    }

    # Pause between loops to make rates realistic
    Start-Sleep -Milliseconds 250
}

Write-Host "`nTraffic generation completed successfully!" -ForegroundColor Green
