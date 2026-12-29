const { test, before, after } = require("node:test");
const assert = require("node:assert/strict");
const { createServer } = require("./server");

let server;
let baseUrl;

before(async () => {
  server = createServer();
  await new Promise((resolve) => server.listen(0, resolve));
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  await new Promise((resolve) => server.close(resolve));
});

test("GET /health returns 200 and status ok", async () => {
  const res = await fetch(`${baseUrl}/health`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { status: "ok" });
});

test("GET / returns defaults when env vars are not set", async () => {
  delete process.env.APP_VERSION;
  delete process.env.APP_MESSAGE;
  process.env.HOSTNAME = "test-pod";

  const res = await fetch(`${baseUrl}/`);
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), {
    app: "eks-gitops-platform",
    version: "dev",
    message: "Hello from Kubernetes",
    pod: "test-pod",
  });
});

test("GET / returns values from env vars", async () => {
  process.env.APP_VERSION = "1.2.3";
  process.env.APP_MESSAGE = "Hello from a test";
  process.env.HOSTNAME = "app-abc123";

  const body = await (await fetch(`${baseUrl}/`)).json();
  assert.equal(body.version, "1.2.3");
  assert.equal(body.message, "Hello from a test");
  assert.equal(body.pod, "app-abc123");
});

test("unknown path returns 404", async () => {
  const res = await fetch(`${baseUrl}/missing`);
  assert.equal(res.status, 404);
  assert.deepEqual(await res.json(), { error: "not found" });
});
