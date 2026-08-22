#!/usr/bin/env node

/**
 * LLM Router Proxy — routes Anthropic Messages API requests to different
 * backends based on the model name prefix.
 *
 * deepseek-*  → DeepSeek API
 * qwen*       → Alibaba Bailian (百炼) Token Plan
 */

import http from "node:http";

// ── Backend config ──────────────────────────────────────────────
const BACKENDS = {
  deepseek: {
    baseUrl: "https://api.deepseek.com/anthropic",
    // OpenAI-compatible base for Codex CLI (Responses API / Chat Completions)
    openaiBaseUrl: "https://api.deepseek.com",
    apiKey: process.env.DEEPSEEK_API_KEY,
    prefix: "deepseek-",
  },
  qwen: {
    baseUrl: "https://token-plan.cn-beijing.maas.aliyuncs.com/apps/anthropic",
    openaiBaseUrl: "https://dashscope.aliyuncs.com/compatible-mode/v1",
    apiKey: process.env.QWEN_API_KEY,
    prefix: "qwen",
  },
  apirouter: {
    baseUrl: "https://co.yes.vg",
    openaiBaseUrl: "https://co.yes.vg/v1",
    apiKey: process.env.APIROUTER_API_KEY,
    prefix: "gpt-",
  },
};

// ── Available models ────────────────────────────────────────────
// These are returned by GET /v1/models for client-side model discovery
const AVAILABLE_MODELS = [
  // DeepSeek models
  { id: "deepseek-v4-pro",     object: "model", created: 1750000000, owned_by: "deepseek" },
  { id: "deepseek-v4-flash",   object: "model", created: 1750000000, owned_by: "deepseek" },
  { id: "deepseek-reasoner",   object: "model", created: 1750000000, owned_by: "deepseek" },
  // Qwen models
  { id: "qwen3.8-max",         object: "model", created: 1750000000, owned_by: "qwen" },
  { id: "qwen3.8-max-preview", object: "model", created: 1750000000, owned_by: "qwen" },
  { id: "qwen3.7-max",         object: "model", created: 1750000000, owned_by: "qwen" },
  { id: "qwen3.7-plus",        object: "model", created: 1750000000, owned_by: "qwen" },
  { id: "qwen3.6-flash",       object: "model", created: 1750000000, owned_by: "qwen" },
];

function resolveBackend(model) {
  if (!model) return { name: "deepseek", ...BACKENDS.deepseek };
  for (const [, cfg] of Object.entries(BACKENDS)) {
    if (model.startsWith(cfg.prefix)) return { name: cfg.prefix, ...cfg };
  }
  // Default fallback to deepseek
  return { name: "deepseek", ...BACKENDS.deepseek };
}

// ── Helpers ──────────────────────────────────────────────────────
function readBody(req) {
  return new Promise((resolve) => {
    const chunks = [];
    req.on("data", (c) => chunks.push(c));
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", () => resolve(Buffer.alloc(0)));
  });
}

// Headers we strip from the forwarded request.
// "accept-encoding" is critical — Node fetch auto-decompresses responses,
// and if we forward the compressed bytes back with the original Content-Encoding
// header, the client gets a ZlibError.
const HEADERS_TO_DROP = new Set([
  "host",
  "connection",
  "x-api-key",
  "authorization",
  "content-length",
  "transfer-encoding",
  "accept-encoding",   // ← fixes ZlibError
]);

function filterHeaders(headers) {
  const out = {};
  for (const [k, v] of Object.entries(headers)) {
    if (!HEADERS_TO_DROP.has(k.toLowerCase())) {
      out[k] = v;
    }
  }
  out["content-type"] = headers["content-type"] || "application/json";
  return out;
}

function jsonResponse(res, code, data) {
  res.writeHead(code, {
    "content-type": "application/json",
    "access-control-allow-origin": "*",
  });
  res.end(JSON.stringify(data));
}

function errorResponse(res, code, message) {
  jsonResponse(res, code, {
    type: "error",
    error: { type: code >= 500 ? "api_error" : "invalid_request_error", message },
  });
}

// ── Built-in endpoint handlers (non-proxy) ──────────────────────
function handleListModels(res) {
  jsonResponse(res, 200, {
    object: "list",
    data: AVAILABLE_MODELS,
  });
}

function handleHealth(res) {
  const keys = {};
  for (const [name, cfg] of Object.entries(BACKENDS)) {
    keys[name] = cfg.apiKey ? "configured" : "MISSING";
  }
  jsonResponse(res, 200, {
    status: "ok",
    uptime: process.uptime(),
    backends: keys,
  });
}

// ── Server ───────────────────────────────────────────────────────
const PORT = parseInt(process.env.PROXY_PORT || "4000", 10);

const server = http.createServer(async (req, res) => {
  const start = Date.now();

  // CORS preflight
  if (req.method === "OPTIONS") {
    res.writeHead(204, {
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "GET, POST, DELETE, OPTIONS",
      "access-control-allow-headers": "*",
      "access-control-max-age": "86400",
    });
    res.end();
    return;
  }

  // ── Built-in endpoints (not proxied) ───────────────────────
  // Codex CLI appends query params (?client_version=...) — match the pathname
  if (req.method === "GET" && req.url.split("?")[0] === "/v1/models") {
    handleListModels(res);
    return;
  }

  if (req.method === "GET" && (req.url === "/health" || req.url === "/")) {
    handleHealth(res);
    return;
  }

  // ── Proxy to backend ──────────────────────────────────────
  try {
    // Read body (empty for GET/HEAD requests)
    const rawBody = await readBody(req);
    const bodyStr = rawBody.toString("utf-8").trim();

    // Parse model from request body; if no body (GET request), use default
    let model = "unknown";
    let modifiedBody = bodyStr;

    // OpenAI wire? (Codex CLI Responses API / Chat Completions) — routed to
    // the OpenAI-compatible base; Anthropic wire keeps the /anthropic base.
    const isOpenAIWire =
      req.url.startsWith("/v1/responses") || req.url.startsWith("/v1/chat/completions");

    if (bodyStr) {
      try {
        const parsed = JSON.parse(bodyStr);
        model = parsed.model || "unknown";

        // ── DeepSeek effort-level enforcement ─────────────────────
        // Claude Code cannot reliably persist "max" effort level
        // (known bugs: schema rejects "max", env var silently downgrades).
        // Fix: inject reasoning_effort="max" at the proxy layer for
        // deepseek-v4-pro, and strip it for subagents (thinking=disabled).
        if (model && model.startsWith("deepseek-") && !isOpenAIWire) {
          const isSubagent = parsed.thinking && parsed.thinking.type === "disabled";

          if (isSubagent) {
            // Subagent: must NOT have reasoning_effort (DeepSeek 400 error)
            let stripped = false;
            if (parsed.reasoning_effort) {
              delete parsed.reasoning_effort;
              stripped = true;
            }
            if (parsed.output_config && parsed.output_config.effort) {
              delete parsed.output_config.effort;
              stripped = true;
              if (Object.keys(parsed.output_config).length === 0) {
                delete parsed.output_config;
              }
            }
            if (stripped) {
              modifiedBody = JSON.stringify(parsed);
              console.error(`[${new Date().toISOString()}] 🔧 subagent: stripped reasoning_effort`);
            }
          } else if (model.includes("v4-pro")) {
            // Main agent using V4-Pro: force "max" effort regardless of
            // what Claude Code sends (which may be silently downgraded)
            let injected = false;

            // Inject top-level reasoning_effort (used by DeepSeek Anthropic compat)
            if (parsed.reasoning_effort !== "max") {
              parsed.reasoning_effort = "max";
              injected = true;
            }

            // Also inject output_config.effort (Responses API path)
            if (!parsed.output_config) {
              parsed.output_config = {};
            }
            if (parsed.output_config.effort !== "max") {
              parsed.output_config.effort = "max";
              injected = true;
            }

            if (injected) {
              modifiedBody = JSON.stringify(parsed);
              console.error(`[${new Date().toISOString()}] 🚀 v4-pro: injected reasoning_effort=max`);
            }
          }
        }
      } catch {
        // Body is not JSON, use default backend
      }
    }

    const backend = resolveBackend(model);

    if (!backend.apiKey) {
      console.error(`[${new Date().toISOString()}] MISSING_API_KEY for ${model} (backend: ${backend.prefix})`);
      errorResponse(res, 500, `API key not configured for backend routing model "${model}". Set ${backend.prefix === "qwen" ? "QWEN_API_KEY" : "DEEPSEEK_API_KEY"} environment variable.`);
      return;
    }

    // Build target URL (preserve query string from req.url)
    // OpenAI wire (Codex) → OpenAI-compatible base with "/v1" stripped
    // (DeepSeek serves /responses and /chat/completions without the prefix);
    // Anthropic wire → /anthropic base, unchanged.
    const targetUrl = isOpenAIWire
      ? `${backend.openaiBaseUrl}${req.url.replace(/^\/v1/, "")}`
      : `${backend.baseUrl}${req.url}`;

    // Forward headers, replacing auth, stripping accept-encoding
    const fwdHeaders = filterHeaders(req.headers);
    if (isOpenAIWire) {
      fwdHeaders["authorization"] = `Bearer ${backend.apiKey}`;
    } else {
      fwdHeaders["x-api-key"] = backend.apiKey;
    }

    console.error(
      `[${new Date().toISOString()}] ${req.method} ${req.url} → ${backend.name} (model: ${model})`
    );

    // Forward the request (use modifiedBody for DeepSeek subagent compat)
    const upstream = await fetch(targetUrl, {
      method: req.method,
      headers: fwdHeaders,
      body: modifiedBody || undefined,
      redirect: "follow",
    });

    // Copy response status + headers, then stream body
    const responseHeaders = {};
    for (const [k, v] of upstream.headers) {
      // Skip compression-related headers since we already decompressed
      if (k.toLowerCase() === "content-encoding") continue;
      if (k.toLowerCase() === "transfer-encoding") continue;
      responseHeaders[k] = v;
    }
    // Add CORS
    responseHeaders["access-control-allow-origin"] = "*";
    res.writeHead(upstream.status, responseHeaders);

    if (upstream.body) {
      const reader = upstream.body.getReader();
      try {
        while (true) {
          const { done, value } = await reader.read();
          if (done) break;
          res.write(value);
        }
      } finally {
        reader.releaseLock();
      }
    }

    res.end();

    const ms = Date.now() - start;
    console.error(`[${new Date().toISOString()}] ${upstream.status} ${ms}ms`);
  } catch (err) {
    console.error(`[${new Date().toISOString()}] ERROR:`, err.message);
    if (!res.headersSent) {
      errorResponse(res, 502, `Proxy error: ${err.message}`);
    }
  }
});

server.listen(PORT, "127.0.0.1", () => {
  console.error(`\n🔀 LLM Router Proxy listening on http://127.0.0.1:${PORT}`);
  console.error(`   DeepSeek API key: ${BACKENDS.deepseek.apiKey ? "✅ configured" : "❌ MISSING"}`);
  console.error(`   Qwen API key:     ${BACKENDS.qwen.apiKey ? "✅ configured" : "❌ MISSING"}`);
  console.error(`\n   Routing table:`);
  console.error(`   deepseek-* → ${BACKENDS.deepseek.baseUrl}`);
  console.error(`   qwen*      → ${BACKENDS.qwen.baseUrl}`);
  console.error(`\n   Endpoints:`);
  console.error(`   GET  /              → health check`);
  console.error(`   GET  /health        → health check`);
  console.error(`   GET  /v1/models     → model list`);
  console.error(`   POST /v1/messages   → proxy to backend\n`);
});

// Graceful shutdown
process.on("SIGTERM", () => server.close());
process.on("SIGINT", () => {
  console.error("\n🛑 Shutting down...");
  server.close();
  process.exit(0);
});
