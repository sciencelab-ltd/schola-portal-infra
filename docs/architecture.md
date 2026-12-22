# Architecture

## Boundary and responsibility

This repository owns the **shared backing services and container network** required by backend and frontend applications. It intentionally does not own:

- application source code (backend APIs, workers, frontend apps);
- host/VM provisioning, OS hardening, or firewall automation.

The reverse proxy (Caddy), backups (restic) and deployment also belong here and are not built yet.

Backend, frontend, and infrastructure repositories live as independent sibling repositories and interact through the shared Docker bridge network (`${INFRA_NETWORK_NAME}`) or loopback host ports (`${BIND_HOST}`).

## Composition model

`compose.yml` is the single root entry point:

1. It defines the logical `infra` bridge network mapped to `${INFRA_NETWORK_NAME}`.
2. It includes modular stack files from `stacks/compose.<stack>.yml`.
3. Every service applies pinned image tags, `json-file` log rotation, explicit `healthcheck` probes, `${RESTART_POLICY}`, and named volumes scoped by `COMPOSE_PROJECT_NAME`.

## Environment isolation

Each environment file sets a distinct `COMPOSE_PROJECT_NAME` and `INFRA_NETWORK_NAME`:

| Environment | Env file | Compose project | Network | Restart policy |
| --- | --- | --- | --- | --- |
| Development | `.env.dev` | `schola-portal-infra-dev` | `schola-portal-infra-dev-net` | `unless-stopped` |
| Staging | `.env.staging` | `schola-portal-infra-staging` | `schola-portal-infra-staging-net` | `unless-stopped` |
| Production | `.env.production` | `schola-portal-infra-prod` | `schola-portal-infra-prod-net` | `always` |

Published ports bind to `${BIND_HOST}` (`127.0.0.1` by default). SeaweedFS ports are published only by `compose.dev.yml`.

## Service connection reference

Internal URLs for containerized backend/frontend services attached to `${INFRA_NETWORK_NAME}`:

- **PostgreSQL 18**: `postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}`
  - First boot runs [`init/postgres/01-init.sh`](../init/postgres/01-init.sh) to enable `unaccent` and `pg_trgm` for search without Vietnamese accents.
- **SeaweedFS (S3 API)**: `http://seaweedfs:8333` (path-style S3 access with `${SEAWEEDFS_S3_ACCESS_KEY}` / `${SEAWEEDFS_S3_SECRET_KEY}`)
  - The S3 port rejects unsigned requests, but the internal filer port `8888` has no login: any container on this network can read every file. Attach only the API and worker here, never the web server or reverse proxy.
  - `seaweedfs-init` runs once after `seaweedfs` becomes healthy to create every bucket listed in `SEAWEEDFS_INIT_BUCKETS`.
