#!/usr/bin/env bash
set -euo pipefail

export HOME=/data
mkdir -p /data
touch /var/log/openclaw-hourly-sync.log

# Load /data/.openclaw/.env into the gateway environment (dotenv-style,
# line-based). Values may contain spaces (e.g. M365_SCOPES), so this must
# NOT be a shell `source`.
ENV_FILE=/data/.openclaw/.env
if [ -f "$ENV_FILE" ]; then
  while IFS= read -r line; do
    case "$line" in ''|\#*) continue;; esac
    key="${line%%=*}"
    case "$key" in *[!A-Za-z0-9_]*|'') continue;; esac
    val="${line#*=}"
    case "$val" in
      \"*\") val="${val#\"}"; val="${val%\"}";;
      \'*\') val="${val#\'}"; val="${val%\'}";;
    esac
    export "$key=$val"
  done < "$ENV_FILE"
fi

# Health/status server on $PORT (Railway healthcheckPath=/health targets it).
# Reports 200 only when the gateway is accepting connections on 18789.
node -e '
const http = require("http");
const net = require("net");
const port = process.env.PORT || 3000;
http.createServer((req, res) => {
  if (req.url === "/health") {
    const s = net.connect(18789, "127.0.0.1");
    const done = (code, body) => { try { s.destroy(); } catch {} res.writeHead(code, {"content-type": "text/plain"}); res.end(body); };
    s.setTimeout(3000, () => done(503, "gateway timeout"));
    s.on("connect", () => done(200, "ok"));
    s.on("error", () => done(503, "gateway down"));
    return;
  }
  res.writeHead(200, {"content-type": "text/plain"});
  res.end("Axis OpenClaw runtime. Gateway on :18789 (token auth). AlphaClaw UI removed 2026-07.");
}).listen(port);
' &

# Apply pending state/config migrations (safe, prompt-free). After a version
# bump the gateway refuses to start while migrations are pending; this clears
# them, and on 2026.9.6+ also brings official npm plugins in line with core.
# Best-effort: the gateway still starts (a blocked migration makes it exit 78
# with its own repair reason), but the doctor exit code is logged, not hidden.
doctor_status=0
openclaw doctor --fix --non-interactive || doctor_status=$?
echo "[entrypoint] openclaw doctor --fix exited ${doctor_status}"

# System cron drives the hourly volume backup. Started after doctor so a backup
# can never snapshot a half-migrated state directory.
cron

# Gateway is the main process; if it dies, the container exits and
# Railway's restart policy (ALWAYS) brings it back.
exec openclaw gateway run
