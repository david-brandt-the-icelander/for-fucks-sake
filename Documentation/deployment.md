# Deployment

**Source of truth:** here, until real pipeline config exists; then the pipeline files win and this says what they do.

The single-player web game is live at https://forfuckssake.today (see `mvp/delivery.md`); everything else here is still the plan.

## Environments

| Environment | Where | Deployed by | Data |
| --- | --- | --- | --- |
| Local | dev machine (`make dev`) | you | fixtures / seeds |
| Single-player | <https://forfuckssake.today> (Cloudflare Worker `for-fucks-sake`, `wrangler.jsonc`) | zizd: every commit on `main` that passes the checks (`.zazzle/zizd/README.md`) | none (browser storage only) |
| Multiplayer staging | optional, a cheap VPS or just local Docker | manual | synthetic |
| Multiplayer prod | one container (`ffs-server`) + Postgres on a small VPS (TBD) | manual `docker compose pull && up -d` at first, CI later | real handles/runs |

## What gets deployed

- **Static web build**: Vite output + WASM + self-hosted fonts (+ base content pack). Versioned by git tag; the content pack hash is shown in the build.
- **Server**: one container image. Env vars, no vendor-specific code (`docs/03-architecture.md` §11).
- **LLM model weights**: not shipped by us; fetched only after player consent from a configured host.

## How a release happens (loose)

1. `make test` green locally, CI green on main.
2. Merge to `main`. zizd checks, builds and deploys the static site and the Worker to production.
3. For the server: build image, deploy, glance at the health check and the logs for a few minutes.
4. If you changed rules or content intentionally, the replay corpus was regenerated in the same commit (AGENTS.md rule).

Anyone with repo write access (just David for now) may deploy. No change windows; avoid deploying multiplayer while a big playtest is on.

## Config and secrets

| Name | Purpose | Set in |
| --- | --- | --- |
| `DATABASE_URL` | Postgres for the server | host env / compose file (never committed) |
| `GM_API_KEY`, `GM_BASE_URL` | server-side LLM provider | host env |
| `CONTENTGEN_API_KEY` | offline content generation | developer's local env only |
| `MODEL_HOST_URL` | where players download local model weights from | build-time config |
| `CLOUDFLARE_API_TOKEN` | deploys the web game (zizd's deploy step, `make deploy`) | zeecrets: the pipeline names it as a `zeecrets:` reference; `make deploy` reads it from the bundle `for-fucks-sake-tools` with `ZAZZLE_TENANT_KEY` (or set it by hand) |
| `ACCOUNTS_JWKS` | the login service's public keys (the Worker) | zeeconfig bucket `for-fucks-sake`; `vars` in `wrangler.jsonc` is the bootstrap |

The rule: every secret lives in **zeecrets** and every configuration value in **zeeconfig**, tenant `t-icelander`
(icelander.net `docs/zeeconfig.md`). The Worker's are registered in `.zazzle/zizd/zeeconfig/` (bucket `for-fucks-sake`)
and `.zazzle/zizd/zeecrets/` (bundle `for-fucks-sake`, no secrets today); the deploy step passes them on
(`.zazzle/zizd/README.md`). The server rows above are for the future server; when it is built, its secrets go into a
zeecrets bundle and its settings into a zeeconfig bucket the same way. Never commit values. Missing `DATABASE_URL` = server refuses to start; missing GM key = server runs with the deterministic fallback.

## Rollback

- **Static site**: redeploy the previous tag. Minutes. Player saves are in their browser and are keyed by content-pack hash, so a rollback must not lose saves (verify before the first public release: TBD).
- **Server**: redeploy previous image. DB migrations should be additive so the old image still works; if one isn't, note it in the PR. Last rehearsed: never (do it once before M6 ships).

## Infrastructure

- **Domain:** `forfuckssake.today`, registered by David, DNS on Cloudflare (same account as icelander.net,
  `ab026008f5aa2bef2dca4cfccd0f70ef`). The bare domain and `www` are Worker custom domains of `for-fucks-sake`;
  Cloudflare manages their DNS records. The zone also keeps a `_dmarc` record and the registrar's `_domainconnect`.
- **Web host:** Cloudflare Workers (static assets), Free plan. Owner: David.
- icelander.net keeps a signed-in copy at `/games/ffs/` (its own repository, `docs/ffs.md` there).
