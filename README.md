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

## Per-service version override (added 2026-09-05)

`ARG OPENCLAW_VERSION` in the Dockerfile is the default pin. Railway injects a
service variable of the same name as a build arg, so a service can run a newer
OpenClaw than the repo default without a repo change:

    railway variable set OPENCLAW_VERSION=2026.9.2 --service <svc> --skip-deploys
    railway redeploy --service <svc> --from-source --yes

This is how Cove (cove-cfv-2 / openclaw-railway-template) moved to 2026.9.2 on
2026-09-05 while Axis (Shalin-Stella) stayed on the repo default. The variable
also protects a service from an accidental downgrade if `main` is rebuilt with
an older pin (OpenClaw 2026.8.1+ migrates sessions into SQLite; older releases
cannot read them). Set `OPENCLAW_SUPERVISOR_MODE=external` on each service too:
tini/Railway own the gateway lifecycle, so OpenClaw must not try to self-update
or manage a native service. Pair it with Railway restart policy ALWAYS so a
clean-exit restart handoff comes back up.
