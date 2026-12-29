# Instructions for coding agents

`AGENTS.md` is the entry point for every coding agent in the OpenSchola infrastructure.

## Project

OpenSchola is a web app (PWA) for students of THPT Chuyên Lương Văn Chánh. Students run it; it is not an official channel of the school. The MVP covers a class space (news, documents, timetable, exams), clubs and exam teams, a private gradebook, and public pages.

| Repository | Owns |
| --- | --- |
| [schola-portal-api](https://github.com/sciencelab-ltd/schola-portal-api) | `api`: TypeScript backend and background jobs |
| [schola-portal-web](https://github.com/sciencelab-ltd/schola-portal-web) | `web`: static files of `app` (PWA) and `admin`, served by Nginx. `cms`: public site and editor (Astro and EmDash) |
| [schola-portal-infra](https://github.com/sciencelab-ltd/schola-portal-infra) | PostgreSQL 18, Versity S3 Gateway, Cloudflare Tunnel and the shared Docker network |

Rules that hold in all three repositories:

- **No real student data** in code, fixtures, logs, issues or screenshots. Use invented data until the school approves the pilot and parents consent.
- **The gradebook is end-to-end encrypted.** Grades are encrypted on the student's device. The server stores ciphertext and wrapped keys only; no role, including Admin, can read grades. Never send a passkey PRF result, a rescue code or a plain grade to the server, and never log one.
- **`cms` never reads data of `api`.** Each has its own database, role, bucket and key.
- **Check permission on every record**, including in search and file downloads. A role is valid only inside its own group (class, club or team).
- **Push notifications say only that there is news.** The content is shown after the app opens.
- **The API stays backward compatible.** Add the new form, move `web` to it, then remove the old one.
- **Work starts from an issue.** Open every pull request from an issue and put `Refs #<number>` at the top.
- **Reuse before building.** Prefer the current stack and maintained open source over new code or new services.

## Before you change something

1. Run `git status --short` and leave work outside your task untouched.
2. Read the guide for the task and the code it touches, including its callers.

| Task | Read |
| --- | --- |
| Services, data ownership, backups | [Architecture](docs/architecture.md) |
| Tunnel routes, Cloudflare Access | [Cloudflare](docs/cloudflare.md) |
| Compose stacks, environment files, networks, volumes | [Docker Compose conventions](.agents/docker-compose-conventions.md) |
| Validation and live start checks | [Testing guidelines](.agents/testing-guidelines.md) |
| Issues, branches, commits, releases | [Git conventions](.agents/git-conventions.md) |

## Working rules

- Everything runs on one VPS in Vietnam. Do not add a service that PostgreSQL or Versity already covers.
- Pin image tags; never use `:latest`. Give each long-running service a health check and log rotation, and keep its data in a named volume.
- Publish no port in staging or production, and never publish the S3 port. `cloudflared` is the only way in.
- Service names, ports, database names, bucket names and access key IDs are shared with the other two repositories. Change one only together with them.
- When the architecture changes, update the [diagrams](docs/diagrams/README.md) in the same pull request.
- Never run `docker compose down -v` on an environment that holds data.
- `scripts/verify.sh` is the default check. Report what you ran and what you could not check.
- Never put credentials in source, logs, fixtures or documentation. Tracked `.env.*` files hold defaults and placeholders only.
- Ask before pushing, opening a pull request, releasing, deleting data or changing an external system.
