const http = require('http');
const url = require('url');

const PORT = 8888;

// Read config and secrets
const greetingMessage = process.env.GREETING_MESSAGE || "Hello from our Node.js Kubernetes Containerized Web Server!";
const protectedVal = process.env.PROTECTED_VAL || "";

console.log("Initialization details:");
console.log(`- Greeting Message: "${greetingMessage}"`);
console.log(`- Sensitive Config (PROTECTED_VAL): Loaded (Length: ${protectedVal.length} characters)`);
if (protectedVal) {
    const masked = "*".repeat(protectedVal.length);
    console.log(`- Masked Sensitive Value: ${masked}`);
} else {
    console.log("- Masked Sensitive Value: NONE LOADED");
}

// In-memory Prometheus metrics storage
const httpRequestsTotal = {};
const apiKeyChecksTotal = { valid: 0, invalid: 0 };
let httpRequestDurationSum = 0;
let httpRequestDurationCount = 0;

function recordRequest(method, path, status, duration) {
    const key = `method="${method}",path="${path}",status="${status}"`;
    httpRequestsTotal[key] = (httpRequestsTotal[key] || 0) + 1;
    httpRequestDurationSum += duration;
    httpRequestDurationCount += 1;
}

const server = http.createServer((req, res) => {
    const start = process.hrtime();
    const parsedUrl = url.parse(req.url, true);
    const pathname = parsedUrl.pathname;

    // Helper to send JSON response and record metrics
    const sendJSON = (status, data) => {
        res.writeHead(status, { 'Content-Type': 'application/json' });
        res.end(JSON.stringify(data, null, 2));

        const diff = process.hrtime(start);
        const durationMs = (diff[0] * 1e3) + (diff[1] / 1e6);
        recordRequest(req.method, pathname, status.toString(), durationMs);
    };

    // Health check endpoint for liveness probe
    if (pathname === '/healthz') {
        sendJSON(200, { status: "healthy" });
        return;
    }

    // Health check endpoint for readiness probe
    if (pathname === '/ready') {
        sendJSON(200, { status: "ready" });
        return;
    }

    // Prometheus metrics endpoint (doesn't record itself to avoid feedback loop)
    if (pathname === '/metrics') {
        res.writeHead(200, { 'Content-Type': 'text/plain; version=0.0.4' });
        
        let output = '';
        
        // 1. Process Uptime
        output += `# HELP process_uptime_seconds Uptime of the application in seconds\n`;
        output += `# TYPE process_uptime_seconds gauge\n`;
        output += `process_uptime_seconds ${process.uptime().toFixed(2)}\n\n`;

        // 2. Process Memory
        const mem = process.memoryUsage();
        output += `# HELP process_memory_usage_bytes Node.js process heap memory usage\n`;
        output += `# TYPE process_memory_usage_bytes gauge\n`;
        output += `process_memory_usage_bytes ${mem.heapUsed}\n\n`;

        // 3. HTTP requests total
        output += `# HELP http_requests_total Total number of HTTP requests\n`;
        output += `# TYPE http_requests_total counter\n`;
        for (const [key, val] of Object.entries(httpRequestsTotal)) {
            output += `http_requests_total{${key}} ${val}\n`;
        }
        output += `\n`;

        // 4. HTTP duration summary
        output += `# HELP http_request_duration_ms HTTP request duration in milliseconds\n`;
        output += `# TYPE http_request_duration_ms summary\n`;
        output += `http_request_duration_ms_sum ${httpRequestDurationSum.toFixed(3)}\n`;
        output += `http_request_duration_ms_count ${httpRequestDurationCount}\n\n`;

        // 5. API Key check count
        output += `# HELP api_key_checks_total Total number of API key verification attempts\n`;
        output += `# TYPE api_key_checks_total counter\n`;
        output += `api_key_checks_total{status="valid"} ${apiKeyChecksTotal.valid}\n`;
        output += `api_key_checks_total{status="invalid"} ${apiKeyChecksTotal.invalid}\n`;
        
        res.end(output);
        return;
    }

    // Protected API endpoint for demonstrating traffic & validation metrics
    if (pathname === '/api/verify') {
        const providedKey = req.headers['x-api-key'] || parsedUrl.query.apiKey;
        if (!providedKey) {
            apiKeyChecksTotal.invalid += 1;
            sendJSON(400, { error: "Bad Request", message: "API key query parameter (?apiKey=...) or header (x-api-key) is missing." });
            return;
        }

        if (providedKey === protectedVal) {
            apiKeyChecksTotal.valid += 1;
            sendJSON(200, { status: "authorized", message: "Access granted! Gemini API Key validated successfully." });
        } else {
            apiKeyChecksTotal.invalid += 1;
            sendJSON(401, { error: "Unauthorized", message: "Invalid Gemini API Key provided." });
        }
        return;
    }

    // Default route
    if (pathname === '/' || pathname === '') {
        sendJSON(200, {
            status: "success",
            message: greetingMessage,
            port: PORT,
            course: "CSE644 Cloud Computing",
            student: "Cunzheng Dong",
            environment: "Kubernetes Local Cluster (KinD)",
            timestamp: new Date().toISOString(),
            secretLoaded: protectedVal ? true : false
        });
        return;
    }

    // Fallback 404
    sendJSON(404, { error: "Not Found", path: pathname });
});

server.listen(PORT, () => {
    console.log(`Server is running on port ${PORT}`);
});
