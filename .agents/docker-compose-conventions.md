# Docker Compose conventions

## Repository scope

This repository provides a fast, modular Docker Compose foundation for the OpenSchola backing services and the network the API and worker use.

Keep application source code and server provisioning outside this repository. Caddy, restic backups and deployment belong here and are not built yet.

## Stack layout and modularity

- `compose.yml` is the single entry point. It declares the shared `infra` bridge network and uses top-level `include:` to load files from `stacks/`.
- Each backing service lives in its own file under `stacks/compose.<stack>.yml` (matching Dependabot's `docker-compose` file pattern).
- Every stack file must validate both via `compose.yml` and standalone (`docker compose -f stacks/compose.<stack>.yml --env-file .env.dev config -q`).
- Do not include the deprecated top-level `version:` key.

## Container best practices

- **Pinned image tags**: Always pin an explicit version tag (for example `postgres:18.7-trixie`). Never use `:latest`. Prefer `-unprivileged`, `-alpine`, or slim official images when available.
- **Healthchecks**: Every long-running service must declare a `healthcheck` with realistic `interval`, `timeout`, `retries`, and `start_period`. Prefer native diagnostics (`pg_isready`) or shell built-ins (`/dev/tcp`) over external binaries that slim images may omit.
- **Logging**: Every service must configure `json-file` log rotation using `${LOG_MAX_SIZE}` and `${LOG_MAX_FILE}` so local disks do not fill up.
- **Restart policy**: Use `${RESTART_POLICY:-unless-stopped}` so `.env.dev` and `.env.staging` default to `unless-stopped` while `.env.production` enforces `always`.
- **Network binding**: Publish host ports as `${BIND_HOST:-127.0.0.1}:${SERVICE_PORT}:<container_port>`. Binding to loopback by default prevents accidental exposure on shared or public networks; operators can explicitly override `BIND_HOST` when needed.
- **Named volumes**: Store stateful data in named Docker volumes scoped by `COMPOSE_PROJECT_NAME` so multiple projects or environments on the same host never collide.
- **Required secrets**: Use `${VAR:?Set VAR in your env file}` for mandatory passwords and keys so Compose fails fast instead of starting with empty credentials.
- **No secrets in command arguments**: they are visible in process listings.

## Shared network contract

All services attach to the logical `infra` network, whose Docker name is `${INFRA_NETWORK_NAME}`.

Only the API and worker connect, because SeaweedFS has no login on its filer port. They connect by declaring:

```yaml
networks:
  infra:
    external: true
    name: ${INFRA_NETWORK_NAME}
```

Services reach each other by Compose service name (`postgres:5432`, `seaweedfs:8333`).

## Environment files

- Track `.env.example`, `.env.dev`, `.env.staging`, and `.env.production` with the same variables, except the SeaweedFS ports, which exist only in development.
- `.env.dev` uses obvious local-only credentials (`dev-*`).
- `.env.staging` and `.env.production` must use explicit `CHANGE_ME_*` placeholders. Real credentials belong in untracked `.env.*.local` files or the runtime environment.
- Give each environment a distinct `COMPOSE_PROJECT_NAME` (`<slug>-dev`, `<slug>-staging`, `<slug>-prod`) and `INFRA_NETWORK_NAME` so environments remain isolated.
