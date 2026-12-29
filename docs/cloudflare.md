# Cloudflare

Cloudflare serves the pages of `app` and `admin` itself. Everything else enters through `cloudflared`, which opens an outbound connection to Cloudflare. The VPS publishes no port. Development does not need any of this.

These steps have not been tried with a real Cloudflare account yet. The routing rules are checked by the smoke test.

## Tunnel

The routes live in [`stacks/compose.cloudflared.yml`](../stacks/compose.cloudflared.yml), so they are reviewed like code. For Cloudflare to use them, create the tunnel from the command line. A tunnel created in the dashboard takes its routes from the dashboard and ignores this file.

1. On an administrator's machine, run `cloudflared tunnel login`, then `cloudflared tunnel create <name>`.
2. Create one DNS record per host: `cloudflared tunnel route dns <name> <host>`.
3. Print the token with `cloudflared tunnel token <name>`.
4. Put `TUNNEL_TOKEN`, `WWW_HOST`, `APP_HOST` and `ADMIN_HOST` in the untracked `.env.<environment>.local` file.

| Host | Path | Service |
| --- | --- | --- |
| `WWW_HOST` | all | `http://cms:4321` |
| `APP_HOST`, `ADMIN_HOST` | `/api/*` | `http://api:1114` |
| anything else | all | 404 |

Use host names one level below the domain, such as `app-staging.example.org`. Cloudflare's free certificate does not cover `app.staging.example.org`.

Check a route without an account:

```bash
docker compose --env-file .env.dev run --rm --no-deps cloudflared \
  tunnel --config /etc/cloudflared/config.yml ingress rule https://app-dev.openschola.example/api/v1/health
```

`COMPOSE_PROFILES=tunnel` starts `cloudflared` together with the other services. It is empty in development.

## Static sites

`app` and `admin` are [static assets of a Worker](https://developers.cloudflare.com/workers/static-assets/) each, deployed from schola-portal-web. Add these routes to the zone, on top of the DNS records of the tunnel:

| Route | Worker |
| --- | --- |
| `APP_HOST/*` | `openschola-app` |
| `APP_HOST/api/*` | None |
| `ADMIN_HOST/*` | `openschola-admin` |
| `ADMIN_HOST/api/*` | None |

The [most specific route wins](https://developers.cloudflare.com/workers/configuration/routing/routes/#matching-behavior), and a route without a Worker goes on to the tunnel. The pages and the API therefore share one origin. Without the two `/api/*` routes, every API call ends on the 404 page.

Use Workers rather than Pages. A Pages project takes the whole host, so `/api` would need code that counts against the daily request limit.

## Access

Cloudflare Access asks for a login before a request reaches the VPS. It is configured in the Cloudflare dashboard, not in this repository, with one Access application per row. Choose the host and path, not the Worker: an application on the Worker would leave `ADMIN_HOST/api/*` open. The more specific path wins:

| Host and path | Access policy |
| --- | --- |
| `ADMIN_HOST`, all paths | Allow administrators |
| `WWW_HOST/_emdash/*` | Allow the editorial team |
| `WWW_HOST/_emdash/api/media/file/*` | Bypass |

The bypass is needed because EmDash 1.8.0 serves the images of public articles from that path. Without it, visitors see articles without images. That path does not check a login, so anyone who has the link of an image in a draft can open it.

Access does not protect `/api/v1/admin` on `APP_HOST`, which reaches the same `api`. `api` must therefore check the Access JWT on its admin routes itself, in addition to the user's role.
