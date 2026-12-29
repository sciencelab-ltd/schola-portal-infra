# Docker Compose conventions

## Repository scope

This repository provides a fast, modular Docker Compose foundation for the OpenSchola backing services, the Cloudflare Tunnel and the network that `api`, `web` and `cms` join.

Keep application source code and server provisioning outside this repository. Backups and deployment belong here and are not built yet.

## Stack layout and modularity

- The [directory table](../docs/architecture.md#directories) says what goes where.
- `compose.yml` is the single entry point. It declares the shared `infra` bridge network and uses top-level `include:` to load files from `stacks/`.
- Each backing service lives in its own file under `stacks/compose.<stack>.yml` (matching Dependabot's `docker-compose` file pattern).
- Every stack file must validate both via `compose.yml` and standalone (`docker compose -f stacks/compose.<stack>.yml --env-file .env.dev config -q`).
- Do not include the deprecated top-level `version:` key.

## Container best practices

- **Pinned image tags**: Always pin an explicit version tag (for example `postgres:18.7-trixie`). Never use `:latest`. Prefer `-unprivileged`, `-alpine`, or slim official images when available.
- **Healthchecks**: Every long-running service must declare a `healthcheck` with realistic `interval`, `timeout`, `retries`, and `start_period`. Prefer native diagnostics (`pg_isready`) or shell built-ins (`/dev/tcp`) over external binaries that slim images may omit.
- **Logging**: Every service must configure `json-file` log rotation using `${LOG_MAX_SIZE}` and `${LOG_MAX_FILE}` so local disks do not fill up.
- **Restart policy**: Use `${RESTART_POLICY:-unless-stopped}` so `.env.dev` and `.env.staging` default to `unless-stopped` while `.env.production` enforces `always`.
- **Network binding**: Stack files publish no port, because `cloudflared` reaches services over the Docker network. Only `compose.dev.yml` may publish one, always on `127.0.0.1`. The compose test checks both.
- **User**: Run a service as a non-root user when its image allows it.
- **One-shot services**: Preparation steps such as `s3-init` use `restart: "no"` and must be safe to run again, because every `up` runs them.
- **Named volumes**: Store stateful data in named Docker volumes scoped by `COMPOSE_PROJECT_NAME` so multiple projects or environments on the same host never collide.
- **Required secrets**: Use `${VAR:?Set VAR in your env file}` for mandatory passwords and keys so Compose fails fast instead of starting with empty credentials.
- **No secrets in command arguments**: they are visible in process listings. The one exception is `init/s3/01-init.sh`, because the Versity admin tool accepts a new secret only that way.

## Shared network contract

All services attach to the logical `infra` network, whose Docker name is `${INFRA_NETWORK_NAME}`.

`api`, `web` and `cms` connect by declaring:

```yaml
networks:
  infra:
    external: true
    name: ${INFRA_NETWORK_NAME}
```

Services reach each other by Compose service name:

| Service | Address | Repository |
| --- | --- | --- |
| `postgres` | `postgres:5432` | infra |
| `s3` | `http://s3:7070` | infra |
| `api` | `http://api:1114` | api |
| `web` | `http://web:8080` | web |
| `cms` | `http://cms:4321` | web |

The `cloudflared` routes use these names. Change one only together with the other repositories.

## Environment files

- Track `.env.example`, `.env.dev`, `.env.staging`, and `.env.production` with the same variables, except `POSTGRES_PORT` and `S3_PORT`, which exist only in `.env.dev` and `.env.example`.
- `.env.dev` uses obvious local-only credentials (`dev-*`).
- Leave every secret empty in `.env.example`, `.env.staging`, and `.env.production`, and read it with `${VAR:?...}`, so that Compose refuses to start when one is missing. Real credentials belong in untracked `.env.*.local` files or the runtime environment.
- `COMPOSE_PROFILES=tunnel` starts `cloudflared`. Keep it empty in `.env.dev`, so development needs no Cloudflare account.
- Give each environment a distinct `COMPOSE_PROJECT_NAME` (`<slug>-dev`, `<slug>-staging`, `<slug>-prod`) and `INFRA_NETWORK_NAME` so environments remain isolated.
