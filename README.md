# axis-openclaw-runtime

Minimal Docker runtime for a vanilla [OpenClaw](https://openclaw.ai) gateway on Railway.
All state (config, agents, memory, workspace, plugins, credentials) lives on a
volume mounted at `/data`; this image is stateless and disposable.

- OpenClaw is pinned exactly via `OPENCLAW_VERSION` in the Dockerfile, and the
  Node base image is pinned too. OpenClaw 2026.10.6+ needs Node 24.22.1+ (or
  26.12.1+); Node 22.23.x truncates SQLite TEXT at embedded NULs. To upgrade, follow
  the runbook below.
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

    railway variable set OPENCLAW_VERSION=2026.10.5 --service <svc> --skip-deploys
    railway redeploy --service <svc> --from-source --yes

This is how Cove (cove-cfv-2 / openclaw-railway-template) moved to 2026.9.2 on
2026-09-05 while Axis (Shalin-Stella) stayed on the repo default. The variable
also protects a service from an accidental downgrade if `main` is rebuilt with
an older pin (OpenClaw 2026.8.1+ migrates sessions into SQLite; older releases
cannot read them). Set `OPENCLAW_SUPERVISOR_MODE=external` on each service too:
tini/Railway own the gateway lifecycle, so OpenClaw must not try to self-update
or manage a native service. Pair it with Railway restart policy ALWAYS so a
clean-exit restart handoff comes back up.

## Upgrade runbook (2026.9.2 -> 2026.9.6 on 2026-09-25; 2026.9.6 -> 2026.9.9 on 2026-10-08; 2026.9.9 -> 2026.10.5 on 2026-10-19; 2026.10.5 -> 2026.11.2 on 2026-11-08; 2026.11.2 -> 2026.12.4 on 2026-12-07)

1. Read the release notes for every version you skip, and pin any default that
   changes behavior in `openclaw.json` before the new version first boots
   (for example `agents.defaults.silentReply.group`, `tools.codeMode` and
   `tools.toolSearch` all changed defaults in 2026.9.6).
2. Take a Railway volume backup of `/data` (dashboard, or the GraphQL
   mutation `volumeInstanceBackupCreate(volumeInstanceId, name) { workflowId }`;
   name it `pre-openclaw-<new> (from <old>) <date>`). OpenClaw's database migrations are
   one-way and downgrades are unsupported: rollback means restoring that backup
   and redeploying the previous deployment, not just re-pinning.
3. Bump the pin (Dockerfile default and/or the `OPENCLAW_VERSION` service
   variable), push, then `railway redeploy --service <svc> --from-source --yes`.
4. On first boot the entrypoint runs `openclaw doctor --fix --non-interactive`
   (migrations, and on 2026.9.6+ official npm plugin alignment) and logs its exit
   code. A gateway that still cannot migrate exits 78 with a repair reason; with
   restart policy ALWAYS that shows up as a restart loop, so watch the logs.
5. Verify inside the container: `openclaw --version`, `openclaw plugins list`,
   `openclaw models status`, `openclaw memory status`, and
   `curl -s 127.0.0.1:18789/readyz` (the Railway `/health` shim only proves the
   port is open).
6. Check the hourly backup still pushes (`tail /var/log/openclaw-hourly-sync.log`).
   A PR merged on GitHub into the backup repo makes plain pushes fail; since
   2026-11-08 the sync script merges origin/main itself and only stops on a conflict.
8. 2026.11.5+ moves Heartbeat into Automations (doctor converts it on first boot)
   and `HEARTBEAT_OK` no longer silences a scheduled reply: workspace
   instructions should say `NO_REPLY`. After the upgrade, check
   `openclaw cron list` for where the converted heartbeat delivers.
7. Stay on stable tags (npm `latest`), never betas: database migrations are
   one-way, and older releases refuse state written by newer ones.
