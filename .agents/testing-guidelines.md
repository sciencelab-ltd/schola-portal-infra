# Testing guidelines

## Verification layers

Keep verification fast, deterministic, and proportional to the change.

| Check | Command | What it proves |
| --- | --- | --- |
| Default quality gate | `scripts/verify.sh` | All `.env.*` files render valid Compose configs, standalone stack files validate, no `:latest` tags, `compose.yml` publishes no port in any environment, development ports stay on `127.0.0.1`, staging and production hold no dev credentials, development starts without `cloudflared`, shell scripts pass syntax checks |
| Live container smoke test | `tests/scripts/test-compose.sh --smoke` | On an isolated Compose project: each role reaches only its own database, each S3 key reaches only its own bucket, Versity does not run as root, data survives recreated containers, both init scripts run twice, and `cloudflared` accepts the rules and picks the right service. Cleans up with `down -v` |
| File hooks and workflow lint | `uvx pre-commit run --all-files` | YAML syntax, trailing newlines, secret scanning (`gitleaks`), `shellcheck`, `actionlint`, and `zizmor` pass |

## Rules

1. Never run `docker compose down -v` against a developer's real `COMPOSE_PROJECT_NAME`. Live smoke tests must always use a unique disposable `COMPOSE_PROJECT_NAME` and `INFRA_NETWORK_NAME` with an `EXIT` trap.
2. When adding or modifying a stack in `stacks/`, verify:
   - `docker compose --env-file "$f" config -q` passes for `.env.example`, `.env.dev`, `.env.staging`, and `.env.production`, with the development secrets added. Without a secret it must fail.
   - Every variable added to a stack file is present in all four `.env.*` files. Development-only ports go in `compose.dev.yml`, `.env.dev` and `.env.example`.
   - Shell scripts in `init/` and `scripts/` pass `bash -n` and `shellcheck`.
3. Do not claim live container runtime behavior from `docker compose config` alone; state clearly whether `--smoke` ran and which services were started.
