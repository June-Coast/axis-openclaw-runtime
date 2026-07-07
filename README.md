# axis-openclaw-runtime

Minimal Docker runtime for a vanilla [OpenClaw](https://openclaw.ai) gateway on Railway.
All state (config, agents, memory, workspace, plugins, credentials) lives on a
volume mounted at `/data`; this image is stateless and disposable.

- OpenClaw is pinned exactly via `OPENCLAW_VERSION` in the Dockerfile. To upgrade:
  bump the pin, push, and let Railway rebuild (or `railway redeploy --from-source`).
- An hourly cron runs `/data/.openclaw/.jme/hourly-git-sync.sh` (kept on the volume)
  to back the state repo up to GitHub via an SSH deploy key.
- The gateway runs in the foreground under tini; crash → container exit → Railway
  restart policy takes over.

This replaced the AlphaClaw-wrapped template (`chrysb/openclaw-railway-template`)
in July 2026. Rollback: point the Railway service source back at that repo.
