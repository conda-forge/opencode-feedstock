import assert from "node:assert/strict"
import { mkdtempSync, rmSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"

const root = mkdtempSync(join(tmpdir(), "opencode-web-test-"))

const server = Bun.spawn(["opencode", "serve", "--stdio"], {
  stdin: "pipe",
  stdout: "pipe",
  stderr: "inherit",
  env: {
    ...process.env,
    OPENCODE_TEST_HOME: root,
    OPENCODE_DISABLE_MODELS_FETCH: "1",
    XDG_CACHE_HOME: join(root, "cache"),
    XDG_CONFIG_HOME: join(root, "config"),
    XDG_DATA_HOME: join(root, "data"),
    XDG_STATE_HOME: join(root, "state"),
  },
})
const timer = setTimeout(() => server.kill(), 30_000)
try {
  const reader = server.stdout.pipeThrough(new TextDecoderStream()).getReader()
  let line = ""
  while (!line.includes("\n")) {
    const next = await reader.read()
    if (next.done) throw new Error("OpenCode exited before announcing its HTTP server")
    line += next.value
  }
  reader.releaseLock()
  const address = new URL(JSON.parse(line.split("\n", 1)[0]).url)
  assert.ok(["localhost", "127.0.0.1", "[::1]"].includes(address.hostname))

  const html = await fetch(new URL("/", address), { signal: AbortSignal.timeout(10_000) })
  assert.equal(html.status, 200)
  assert.match(html.headers.get("content-type") ?? "", /text\/html/)
  assert.match(await html.text(), /boot\.js/)

  const wasm = await fetch(new URL("/app_bg.wasm", address), { signal: AbortSignal.timeout(15_000) })
  assert.equal(wasm.status, 200)
  assert.equal(Buffer.from(await wasm.arrayBuffer()).subarray(0, 4).toString("hex"), "0061736d")

  server.stdin.end()
  assert.equal(await server.exited, 0)
} finally {
  clearTimeout(timer)
  if (server.exitCode === null) {
    server.kill()
    await server.exited
  }
  rmSync(root, { recursive: true, force: true })
}
