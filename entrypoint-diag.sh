#!/usr/bin/env bash
# TEMPORARY DIAGNOSTIC MODE (Cove migration surgery, 2026-07-16). Health
# returns 200 unconditionally so the container stays up for SSH; the gateway
# is NOT started. Revert to entrypoint.sh when done.
set -uo pipefail
export HOME=/data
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
node -e 'require("http").createServer((q,r)=>{r.writeHead(200);r.end("diag")}).listen(process.env.PORT||3000)' &
echo "=== DIAG: doctor lint ==="
openclaw doctor --lint --json 2>&1 | head -c 6000
echo
echo "=== DIAG: sleeping for ssh ==="
exec sleep infinity
