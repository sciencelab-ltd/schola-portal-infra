# OpenSchola Infra

Backing services of OpenSchola, the student portal for THPT Chuyên Lương Văn Chánh, run with Docker Compose. [schola-portal-api](https://github.com/sciencelab-ltd/schola-portal-api) connects to them.

| Service | Purpose | Development ports (`127.0.0.1`) | Address on the Docker network |
| --- | --- | --- | --- |
| [PostgreSQL 18](stacks/compose.postgres.yml) | Data, job queue, search without accents | `5432` | `postgres:5432` |
| [SeaweedFS](stacks/compose.seaweedfs.yml) | Documents and images over S3 | `8333`, `8888`, `9333` | `seaweedfs:8333` |

HTTPS routing (Caddy), backups (restic), monitoring and deployment are not built yet.

## Run locally

```bash
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml up -d
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml ps
docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml down
```

`down` keeps the data volumes. [`compose.dev.yml`](compose.dev.yml) publishes the SeaweedFS ports on your machine; staging and production leave them closed because the filer and master have no login.

## Check a change

```bash
scripts/verify.sh                       # configuration
tests/scripts/test-compose.sh --smoke   # starts a disposable copy of the services
```

## Environments

`.env.dev`, `.env.staging` and `.env.production` hold defaults and placeholders only. Put real credentials in an untracked `.env.<environment>.local` file:

```bash
docker compose --env-file .env.production --env-file .env.production.local up -d
```

## Learn more

- [Architecture](docs/architecture.md)
- [Contributing](CONTRIBUTING.md)
- [Repository settings](docs/repository-setup.md)

## License

[MIT](LICENSE).
