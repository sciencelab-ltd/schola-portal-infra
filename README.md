# OpenSchola Infra

Backing services and the entry point of OpenSchola, the student portal for THPT Chuyên Lương Văn Chánh, run with Docker Compose.

| Service | Purpose | Address on the Docker network |
| --- | --- | --- |
| [`postgres`](stacks/compose.postgres.yml) | PostgreSQL 18, one database per application | `postgres:5432` |
| [`s3`](stacks/compose.s3.yml) | [Versity S3 Gateway](https://github.com/versity/versitygw), one bucket per application | `http://s3:7070` |
| [`cloudflared`](stacks/compose.cloudflared.yml) | Cloudflare Tunnel, sends each host and path to its service | none |

The applications live in [schola-portal-api](https://github.com/sciencelab-ltd/schola-portal-api) (`api`) and [schola-portal-web](https://github.com/sciencelab-ltd/schola-portal-web) (`cms`, `app` and `admin`). `api` and `cms` join the same Docker network; `app` and `admin` are [static files on Cloudflare](docs/cloudflare.md#static-sites). See the [system diagrams](docs/diagrams/README.md) for the whole picture.

Backups, monitoring and deployment are not built yet.

## Run locally

You need Docker with Compose, and no Cloudflare account.

```bash
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml up -d
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml ps -a
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml down
```

`s3-volume` and `s3-init` prepare the storage and then exit with code 0. Because of them, `up --wait` on the whole stack reports a failure; wait for `postgres` and `s3` instead. `down` keeps the data volumes.

[`compose.dev.yml`](compose.dev.yml) publishes PostgreSQL on `127.0.0.1:5432` and S3 on `127.0.0.1:7070`, for code that runs outside Docker. Change `POSTGRES_PORT` or `S3_PORT` if a port is taken. Staging and production publish no port.

## Connect an application

Join the external network `${INFRA_NETWORK_NAME}` (`schola-portal-infra-dev-net` in development), then use:

| Variable | `api` | `cms` |
| --- | --- | --- |
| `DATABASE_URL` | `postgresql://schola_api:dev-api-db-password@postgres:5432/schola_api` | `postgresql://schola_cms:dev-cms-db-password@postgres:5432/schola_cms` |
| `S3_ENDPOINT` | `http://s3:7070` | `http://s3:7070` |
| `S3_REGION` | `us-east-1` | `us-east-1` |
| `S3_BUCKET` | `class-files` | `cms-media` |
| `S3_ACCESS_KEY_ID` | `schola-api` | `schola-cms` |
| `S3_SECRET_ACCESS_KEY` | `dev-s3-api-secret` | `dev-s3-cms-secret` |

The passwords and secrets above are the [`.env.dev`](.env.dev) values. The other names are the same in every environment. Outside Docker in development, use `127.0.0.1` instead of `postgres` and `s3`. Use path-style S3 requests.

## Check a change

```bash
scripts/verify.sh                       # configuration
tests/scripts/test-compose.sh --smoke   # starts a disposable copy and checks access, restarts and routes
```

## Staging and production

`.env.staging` and `.env.production` hold defaults and example host names. Their secrets are empty, so Compose refuses to start until each one is set. Put real credentials and host names in an untracked `.env.<environment>.local` file, and generate each secret with `openssl rand -hex 32`:

```bash
docker compose --env-file .env.production --env-file .env.production.local up -d
docker compose --env-file .env.production --env-file .env.production.local wait s3-init
```

`up -d` reports success even when `s3-init` fails, so the second command must exit with code 0.

Set up the tunnel and Cloudflare Access first, as described in [Cloudflare](docs/cloudflare.md).

## Learn more

- [Architecture](docs/architecture.md), including [secret changes](docs/architecture.md#change-a-secret) and [backup rules](docs/architecture.md#backups)
- [System diagrams](docs/diagrams/README.md) (in Vietnamese)
- [Cloudflare](docs/cloudflare.md)
- [Contributing](CONTRIBUTING.md)
- [Repository settings](docs/repository-setup.md)

## License

[MIT](LICENSE).
