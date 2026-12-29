#!/usr/bin/env bash
# One database and one role per application. Runs by itself on an empty volume;
# safe to run again, for example to apply a changed password.
set -euo pipefail

create_app() { # <database and role> <environment variable with the password>
  psql -v ON_ERROR_STOP=1 -U postgres -d postgres -v app="$1" -v password_env="$2" <<'SQL'
\getenv password :password_env
SELECT format('CREATE ROLE %I', :'app')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'app') \gexec
ALTER ROLE :"app" PASSWORD :'password';
SELECT format('CREATE DATABASE %I OWNER %I', :'app', :'app')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'app') \gexec
REVOKE ALL ON DATABASE :"app" FROM PUBLIC;
SQL
}

create_app schola_api SCHOLA_API_DB_PASSWORD
create_app schola_cms SCHOLA_CMS_DB_PASSWORD

psql -v ON_ERROR_STOP=1 -U postgres -d postgres <<'SQL'
-- PostgreSQL lets every role connect to these two databases by default.
REVOKE ALL ON DATABASE postgres, template1 FROM PUBLIC;
\connect schola_api
CREATE EXTENSION IF NOT EXISTS unaccent;
CREATE EXTENSION IF NOT EXISTS btree_gist;
\connect schola_cms
CREATE EXTENSION IF NOT EXISTS unaccent;
-- Last, so that a run that stops halfway lets no application in. The health check looks for schola_cms.
ALTER ROLE schola_api LOGIN;
ALTER ROLE schola_cms LOGIN;
SQL
