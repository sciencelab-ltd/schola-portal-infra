# Architecture

## Scope

This repository owns the backing services, the entry point (Cloudflare Tunnel) and the Docker network that `api` and `cms` join. Backups and deployment belong here too and are not built yet.

It does not own application code, host provisioning, OS hardening or firewall rules.

The [system diagrams](diagrams/system-architecture/system-architecture.md) show all three repositories together.

## Directories

| Directory | Holds | Does not hold | Used by |
| --- | --- | --- | --- |
| `stacks/` | One Compose file per backing service or entry point | Published ports, application services | `compose.yml` |
| `init/<service>/` | Scripts that prepare a service and are safe to run again | Migrations, which belong to the application repositories | The service's stack file |
| `scripts/` | Checks that a contributor or CI runs | Anything that changes a running environment | People, CI |
| `scripts/ops/` | Backup and restore scripts, once the [open questions](#backups) are answered. Empty today | Checks | The operator of the VPS |
| `tests/scripts/` | Tests of the stacks and init scripts | Tests of `api`, `app`, `admin` or `cms` | `scripts/verify.sh`, CI |
| `docs/` | Guides and diagrams | Real host names, credentials | People |

A new service gets `stacks/compose.<service>.yml`, a line in `compose.yml` and, if it needs preparation, `init/<service>/`. `compose.dev.yml` is the only file that publishes ports. `tests/scripts/test-compose.sh` fails when a stack file publishes one, or when a development port is open beyond `127.0.0.1`.

## Composition

`compose.yml` is the only entry point. It defines the `infra` network, named `${INFRA_NETWORK_NAME}`, and includes one file per stack from `stacks/`.

| Environment | Env file | Compose project | Restart policy | Ports on the host | `cloudflared` |
| --- | --- | --- | --- | --- | --- |
| Development | `.env.dev` | `schola-portal-infra-dev` | `unless-stopped` | PostgreSQL and S3 on `127.0.0.1`, through `compose.dev.yml` | Off |
| Staging | `.env.staging` | `schola-portal-infra-staging` | `unless-stopped` | None | On |
| Production | `.env.production` | `schola-portal-infra-prod` | `always` | None | On |

## PostgreSQL

[`init/postgres/01-init.sh`](../init/postgres/01-init.sh) creates:

| Database | Owner | Extensions |
| --- | --- | --- |
| `schola_api` | `schola_api` | `unaccent`, `btree_gist` |
| `schola_cms` | `schola_cms` | `unaccent` |

Neither role is a superuser, and neither can connect to any other database. `schola_api` owns its tables, and an owner bypasses row-level security unless the table uses `FORCE ROW LEVEL SECURITY`.

Migrations belong to the application repositories.

`api` needs one thing that `cms` owns: the published public exams, for search. It will ask `cms` at `http://cms:4321` instead of reading `schola_cms`. `cms` ignores accents in the search and returns published posts only. This call is planned and not built yet.

## Object storage

Versity S3 Gateway stores each object as a plain file in the `s3_data` volume. Object metadata and bucket ownership are extended attributes (xattrs), so the file system must support them.

| Bucket | Owner and access key ID | Used by |
| --- | --- | --- |
| `class-files` | `schola-api` | `api` |
| `cms-media` | `schola-cms` | `cms` |

- The gateway runs as uid 1000 and flushes every write to disk (`--fsync`) before it answers.
- `s3-volume` gives the empty volume to uid 1000. `s3-init` runs [`init/s3/01-init.sh`](../init/s3/01-init.sh) on every `up` to create the buckets and keys.
- The admin API listens on `127.0.0.1` inside the `s3` container. `s3-init` reaches it by sharing that container's network.
- Browsers never reach S3. `api` and `cms` receive and send every file themselves. `compose.dev.yml` opens the S3 port on `127.0.0.1` for development tools; staging and production do not.
- In v1.12.0, an `aws-chunked` upload that breaks off can leave a damaged object ([versitygw#2832](https://github.com/versity/versitygw/issues/2832), still open on 29 December 2026). Send a whole file in one request, without multipart. Check that issue before changing the version.

## Change a secret

1. Change the value in the untracked `.env.<environment>.local` file and run `up -d` again. For an S3 key, `s3-init` applies it: run `wait s3-init` with the same options, and continue only if it exits with code 0. Otherwise some keys may have changed and others not: fix the cause and run `up -d` again.
2. For `SCHOLA_API_DB_PASSWORD` or `SCHOLA_CMS_DB_PASSWORD`, also run the PostgreSQL script, because PostgreSQL runs it by itself only on an empty volume:

   ```bash
   docker compose --env-file .env.production --env-file .env.production.local \
     exec postgres /docker-entrypoint-initdb.d/01-init.sh
   ```

3. Update the application that uses the secret and restart it.

`POSTGRES_PASSWORD` takes effect only when the volume is created. Change the superuser password later with `ALTER ROLE postgres PASSWORD`.

## Backups

No backup service exists yet. The storage location, the schedule and the retention period are not decided, and **no real data may be stored before they are**. These rules already hold:

1. **Export both databases first, then copy the files.** A database that points to a missing file is broken; an extra file that no row mentions is harmless.
2. **Keep xattrs.** A copy without them loses content types, checksums and bucket ownership.
3. **Treat a copy of `s3_data` as a secret.** `/data/iam` holds the S3 secret keys as plain JSON, so encrypt the backup. The folder can also be left out, because `s3-init` creates the keys again from the env file.
4. **Deleted data must stay deleted.** After a restore, repeat every deletion requested since that backup was made.
5. **A backup counts only after a restore test.**
