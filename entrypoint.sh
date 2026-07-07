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

# System cron drives the hourly volume backup.
cron

# Gateway is the main process; if it dies, the container exits and
# Railway's restart policy (ON_FAILURE) brings it back.
exec openclaw gateway run
