const http = require("http");

const PORT = Number(process.env.PORT || 8080);

function send(res, status, body) {
  res.writeHead(status, { "Content-Type": "application/json" });
  res.end(JSON.stringify(body));
}

function createServer() {
  return http.createServer((req, res) => {
    const path = new URL(req.url, "http://localhost").pathname;

    // Used by the readiness and liveness probes
    if (req.method === "GET" && path === "/health") {
      return send(res, 200, { status: "ok" });
    }

    // Values are read per request, so tests and ConfigMap changes need no code change
    if (req.method === "GET" && path === "/") {
      return send(res, 200, {
        app: "eks-gitops-platform",
        version: process.env.APP_VERSION || "dev",
        message: process.env.APP_MESSAGE || "Hello from Kubernetes",
        pod: process.env.HOSTNAME,
      });
    }

    send(res, 404, { error: "not found" });
  });
}

if (require.main === module) {
  const server = createServer();

  server.listen(PORT, () => {
    console.log(`Listening on port ${PORT}`);
  });

  // Kubernetes sends SIGTERM before it stops a pod
  process.on("SIGTERM", () => {
    console.log("SIGTERM received, closing server");
    server.close(() => process.exit(0));
  });
}

module.exports = { createServer };
