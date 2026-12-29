#!/usr/bin/env bash
# Validates Compose definitions across all environments, guards environment hygiene,
# and optionally runs a live container smoke check (`--smoke`).
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT_DIR"

SMOKE=false
if [[ "${1:-}" == "--smoke" ]]; then
  SMOKE=true
fi

if ! command -v docker >/dev/null 2>&1; then
  printf 'Required command not found: docker\n' >&2
  exit 1
fi

# The other templates leave their secrets empty, so the checks add the development ones.
secrets="$(mktemp)"
bad_example="$(mktemp --suffix .yml)"
trap 'rm -f "$secrets" "$bad_example"' EXIT
grep -E '^[A-Z0-9_]+_(PASSWORD|KEY|TOKEN)=' .env.dev >"$secrets"

for env_file in .env.example .env.dev .env.staging .env.production; do
  if [[ ! -f "$env_file" ]]; then
    printf 'Missing required environment file: %s\n' "$env_file" >&2
    exit 1
  fi
  printf 'Validating compose.yml with %s\n' "$env_file"
  docker compose --env-file "$env_file" --env-file "$secrets" config -q
done

docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml config -q

# Prints how many ports a configuration publishes, and how many of them on 127.0.0.1 only.
count_ports() { # <docker compose options>
  docker compose --profile '*' "$@" config | awk '
    /^ +(- )?mode: (ingress|host)$/ { all++ }
    /^ +(- )?host_ip: 127\.0\.0\.1$/ { loopback++ }
    END { print all + 0, loopback + 0 }'
}

# cloudflared reaches the services over the Docker network, so no stack file publishes a port.
for env_file in .env.example .env.dev .env.staging .env.production; do
  if [[ "$(count_ports --env-file "$env_file" --env-file "$secrets")" != '0 0' ]]; then
    printf 'Stack files must not publish a port (%s). Only compose.dev.yml may.\n' "$env_file" >&2
    exit 1
  fi
done
if [[ "$(count_ports --env-file .env.dev -f compose.yml -f compose.dev.yml)" != '2 2' ]]; then
  printf 'Development must publish PostgreSQL and S3, both on 127.0.0.1 only.\n' >&2
  exit 1
fi
# The check itself must notice a port that is open to the network.
printf 'services: { s3: { ports: ["7070:7070", { name: named, target: 7071, published: "7071" }] } }\n' >"$bad_example"
if [[ "$(count_ports --env-file .env.production --env-file "$secrets" -f compose.yml -f "$bad_example")" != '2 0' ]]; then
  printf 'The port check does not notice a published port.\n' >&2
  exit 1
fi

# Development must start without a Cloudflare account.
if docker compose --env-file .env.dev config --services | grep -qx cloudflared; then
  printf '.env.dev must not start cloudflared.\n' >&2
  exit 1
fi

# Every stack file must also validate cleanly on its own.
shopt -s nullglob
stack_files=(stacks/compose.*.yml)
shopt -u nullglob
if (( ${#stack_files[@]} == 0 )); then
  printf 'Expected at least one stack file in stacks/.\n' >&2
  exit 1
fi
for stack_file in "${stack_files[@]}"; do
  printf 'Validating standalone %s\n' "$stack_file"
  docker compose -f "$stack_file" --env-file .env.dev config -q
done

# A secret in a tracked template is public, so only .env.dev may hold one.
for env_file in .env.example .env.staging .env.production; do
  if grep -Eq '^\s*[A-Z0-9_]+_(PASSWORD|KEY|TOKEN)\s*=\s*\S' "$env_file"; then
    printf '%s must leave its secrets empty.\n' "$env_file" >&2
    exit 1
  fi
done
# Compose must refuse to start when any one of them is missing.
while read -r name; do
  if env "$name=" docker compose --env-file .env.production --env-file "$secrets" config -q 2>/dev/null; then
    printf 'Compose starts without %s. Its stack file must require it with ":?".\n' "$name" >&2
    exit 1
  fi
done < <(cut -d= -f1 "$secrets")

# Ensure production uses restart: always.
if ! grep -Eq '^RESTART_POLICY=always$' .env.production; then
  printf '.env.production must set RESTART_POLICY=always.\n' >&2
  exit 1
fi

# Ensure no stack uses mutable :latest tags.
if grep -En 'image:[[:space:]]*[^[:space:]]+:latest([[:space:]]|$)' stacks/compose.*.yml; then
  printf 'Pin explicit image tags in stacks/compose.*.yml instead of :latest.\n' >&2
  exit 1
fi

# Validate shell syntax of any init scripts.
while IFS= read -r -d '' script; do
  bash -n "$script"
done < <(find init scripts tests/scripts -type f -name '*.sh' -print0 2>/dev/null || true)

printf 'Compose configuration checks passed (%s stack file(s)).\n' "${#stack_files[@]}"

if [[ "$SMOKE" != true ]]; then
  exit 0
fi

# --- Live checks on a disposable Compose project ---
export COMPOSE_PROJECT_NAME="infra-smoke-$$"
export INFRA_NETWORK_NAME="${COMPOSE_PROJECT_NAME}-net"
# Port 0 lets Docker pick free ports, so the test never clashes with a running development stack.
export POSTGRES_PORT=0 S3_PORT=0
compose() { docker compose --env-file .env.dev -f compose.yml -f compose.dev.yml "$@"; }
cleanup() {
  rm -f "$secrets" "$bad_example"
  compose down -v --remove-orphans >/dev/null 2>&1 || true
}
trap cleanup EXIT

fail() {
  printf 'FAILED: %s\n' "$1" >&2
  compose logs --tail 50 >&2 || true
  exit 1
}

set -a
# shellcheck source=/dev/null
source <(grep -E '^[A-Z0-9_]+_(PASSWORD|KEY|HOST)=' .env.dev)
set +a

# Connects over the network, where a password is required. Prints the query result.
sql() { # <role> <password> <database> <query>
  compose exec -T -e PGPASSWORD="$2" postgres psql -h postgres -v ON_ERROR_STOP=1 -tAc "$4" -U "$1" -d "$3" 2>&1
}

# Prints the HTTP status of a signed S3 request.
s3() { # <access key ID> <secret key> <method> <path> [body]
  docker run --rm --network "${S3_FROM:-$INFRA_NETWORK_NAME}" curlimages/curl:8.24.0 -sS -o /dev/null -w '%{http_code}' \
    --aws-sigv4 'aws:amz:us-east-1:s3' --user "$1:$2" -X "$3" ${5:+--data-binary "$5"} "http://${S3_ADDRESS:-s3:7070}/$4"
}

expect() { # <description> <expected> <actual>
  [[ "$3" == "$2" ]] || fail "$1: expected '$2', got '$3'"
  printf '  ok: %s\n' "$1"
}

start() {
  # "--wait" on the whole stack fails when a one-shot service such as s3-init exits, even with code 0.
  compose up -d --quiet-pull 2>/dev/null || fail 'the stack did not start'
  compose up -d --wait --wait-timeout 120 postgres s3 2>/dev/null || fail 'a service did not become healthy'
  expect 's3-init finished without an error' 0 "$(docker wait "$(compose ps -aq s3-init)")"
}

printf 'Starting the stack from empty volumes\n'
start

printf 'PostgreSQL: each role reaches its own database only\n'
for app in api cms; do
  password_var="SCHOLA_${app^^}_DB_PASSWORD"
  role="schola_$app"
  expect "$role is not a superuser and cannot create roles or databases" 'f|f|f|f' \
    "$(sql "$role" "${!password_var}" "$role" 'SELECT rolsuper, rolcreaterole, rolcreatedb, rolbypassrls FROM pg_roles WHERE rolname = current_user')"
  for database in schola_api schola_cms postgres template1; do
    [[ "$database" == "$role" ]] && continue
    if ! output="$(sql "$role" "${!password_var}" "$database" 'SELECT 1')" && [[ "$output" == *'permission denied for database'* ]]; then
      printf '  ok: %s cannot connect to %s\n' "$role" "$database"
    else
      fail "$role on $database: $output"
    fi
  done
done
if sql schola_api wrong-password schola_api 'SELECT 1' >/dev/null; then
  fail 'PostgreSQL accepts a wrong password over the network'
fi
extensions="SELECT string_agg(extname, ',' ORDER BY extname) FROM pg_extension WHERE extname <> 'plpgsql'"
expect 'extensions in schola_api' 'btree_gist,unaccent' "$(sql schola_api "$SCHOLA_API_DB_PASSWORD" schola_api "$extensions")"
expect 'extensions in schola_cms' 'unaccent' "$(sql schola_cms "$SCHOLA_CMS_DB_PASSWORD" schola_cms "$extensions")"

printf 'S3: each key reaches its own bucket only\n'
expect 'schola-api writes to class-files' 200 "$(s3 schola-api "$S3_API_SECRET_KEY" PUT class-files/smoke.txt smoke)"
expect 'schola-cms writes to cms-media' 200 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" PUT cms-media/smoke.txt smoke)"
expect 'schola-cms cannot read class-files' 403 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" GET class-files/smoke.txt)"
expect 'schola-cms cannot list class-files' 403 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" GET class-files)"
expect 'schola-cms cannot write to class-files' 403 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" PUT class-files/other.txt smoke)"
expect 'schola-cms cannot delete from class-files' 403 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" DELETE class-files/smoke.txt)"
expect 'schola-api cannot read cms-media' 403 "$(s3 schola-api "$S3_API_SECRET_KEY" GET cms-media/smoke.txt)"
expect 'schola-api cannot create a bucket' 403 "$(s3 schola-api "$S3_API_SECRET_KEY" PUT extra-bucket)"
expect 'an unsigned request is rejected' 403 \
  "$(docker run --rm --network "$INFRA_NETWORK_NAME" curlimages/curl:8.24.0 -sS -o /dev/null -w '%{http_code}' http://s3:7070/class-files/smoke.txt)"
if docker run --rm --network "$INFRA_NETWORK_NAME" curlimages/curl:8.24.0 -s -o /dev/null http://s3:7071; then
  fail 'the Versity admin API is reachable from the Docker network'
fi
expect 'schola-api reads class-files through the development port' 200 \
  "$(S3_FROM=host S3_ADDRESS="$(compose port s3 7070)" s3 schola-api "$S3_API_SECRET_KEY" GET class-files/smoke.txt)"
expect 'Versity does not run as root' 1000 "$(compose exec -T s3 stat -c %u /proc/1)"

printf 'Recreating the containers: data stays, both init scripts run a second time\n'
sql schola_api "$SCHOLA_API_DB_PASSWORD" schola_api 'CREATE TABLE smoke AS SELECT 42 AS answer' >/dev/null
compose down >/dev/null 2>&1
start
compose exec -T postgres /docker-entrypoint-initdb.d/01-init.sh >/dev/null || fail 'the PostgreSQL init script fails on its second run'
expect 'the table is still there' 42 "$(sql schola_api "$SCHOLA_API_DB_PASSWORD" schola_api 'SELECT answer FROM smoke')"
expect 'the file is still there' 200 "$(s3 schola-api "$S3_API_SECRET_KEY" GET class-files/smoke.txt)"
expect 'schola-cms still cannot read class-files' 403 "$(s3 schola-cms "$S3_CMS_SECRET_KEY" GET class-files/smoke.txt)"

printf 'PostgreSQL: an init script that stops halfway lets no application in\n'
compose exec -T postgres psql -q -U postgres -c 'DROP DATABASE schola_api' -c 'DROP DATABASE schola_cms' \
  -c 'DROP ROLE schola_api' -c 'DROP ROLE schola_cms'
# Stops after schola_cms is created and before other roles lose access to it.
if sed "s|^REVOKE ALL ON DATABASE :|SELECT 1/(:'app' <> 'schola_cms')::int;\n&|" init/postgres/01-init.sh |
  compose exec -T postgres bash >/dev/null 2>&1; then
  fail 'the broken init script reports success'
fi
for app in api cms; do
  password_var="SCHOLA_${app^^}_DB_PASSWORD"
  output="$(sql "schola_$app" "${!password_var}" schola_cms 'SELECT 1' || true)"
  [[ "$output" == *'not permitted to log in'* ]] || fail "schola_$app after a broken init script: $output"
done
health_check="$(docker inspect -f '{{index .Config.Healthcheck.Test 1}}' "$(compose ps -q postgres)")"
if compose exec -T postgres sh -c "$health_check"; then
  fail 'PostgreSQL is healthy after a broken init script'
fi
compose exec -T postgres /docker-entrypoint-initdb.d/01-init.sh >/dev/null 2>&1 || fail 'the init script cannot finish an earlier broken run'
compose exec -T postgres sh -c "$health_check" || fail 'PostgreSQL stays unhealthy after the init script has finished'
expect 'a second run finishes the work' 1 "$(sql schola_cms "$SCHOLA_CMS_DB_PASSWORD" schola_cms 'SELECT 1')"

printf 'cloudflared: routes by host and path\n'
ingress() { compose run --rm --no-deps cloudflared tunnel --config /etc/cloudflared/config.yml ingress "$@" 2>/dev/null; }
ingress validate | grep -qx OK || fail 'cloudflared rejects the ingress rules'
route() { # <URL> <expected service>
  expect "$1 -> $2" "$2" "$(ingress rule "$1" | awk '$1 == "service:" { print $2 }')"
}
route "https://$WWW_HOST/" http://cms:4321
route "https://$WWW_HOST/_emdash/admin" http://cms:4321
route "https://$WWW_HOST/api/v1/health" http://cms:4321
for host in "$APP_HOST" "$ADMIN_HOST"; do
  route "https://$host/" http://web:8080
  route "https://$host/apiary" http://web:8080
  route "https://$host/lop/api/" http://web:8080
  route "https://$host/api/v1/health" http://api:1114
  route "https://$host/api/auth/session" http://api:1114
done
route https://other.example/ http_status:404

printf 'Live smoke test passed.\n'
