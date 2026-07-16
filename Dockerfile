# Vanilla OpenClaw runtime for Railway.
# State (config, agents, memory, workspace, plugins) lives on the volume at /data.
FROM node:22-bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl procps python3 make g++ tini cron openssh-client ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Exact pin. Bump deliberately, then redeploy.
ARG OPENCLAW_VERSION=2026.7.1
RUN npm install -g openclaw@${OPENCLAW_VERSION} && npm cache clean --force

# Hourly git backup of /data/.openclaw; the sync script lives on the volume
# so it can be adjusted without an image rebuild.
COPY hourly-sync.cron /etc/cron.d/openclaw-hourly-sync
RUN chmod 0644 /etc/cron.d/openclaw-hourly-sync

COPY entrypoint-diag.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && mkdir -p /data

ENV HOME=/data

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/entrypoint.sh"]
