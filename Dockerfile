# Vanilla OpenClaw runtime for Railway.
# State (config, agents, memory, workspace, plugins) lives on the volume at /data.
# OpenClaw 2026.10.6+ requires Node 24.22.1+ on the 24 line (the October 2026
# Node security release; older Node makes install/update refuse). 2026.9.3+ also
# rules out Node 22.23.x, which truncates SQLite TEXT at embedded NULs.
# Node 24.24.0 includes the December 9, 2026 security fixes.
# Stay on bookworm for the Python virtual environments on the volume.
FROM node:24.24.0-bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl procps python3 make g++ tini cron openssh-client ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Exact pin. Bump deliberately, then redeploy.
# OpenClaw's install docs call for --allow-scripts=openclaw on npm 11.16+/12
# (Node 24.21 bundles npm 11.19): its postinstall validates the Node runtime.
ARG OPENCLAW_VERSION=2026.12.4
RUN npm install -g openclaw@${OPENCLAW_VERSION} --allow-scripts=openclaw && npm cache clean --force

# Hourly git backup of /data/.openclaw; the sync script lives on the volume
# so it can be adjusted without an image rebuild.
COPY hourly-sync.cron /etc/cron.d/openclaw-hourly-sync
RUN chmod 0644 /etc/cron.d/openclaw-hourly-sync

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh && mkdir -p /data

ENV HOME=/data

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/entrypoint.sh"]
