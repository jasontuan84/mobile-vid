# MobileVID Library

A shared catalog of videos and sounds for the MobileVID app. Admins upload
and tag files in a web dashboard; the app searches the published ones and
downloads them into a project.

```
backend/
  shared/   Zod schemas and types used by both the service and the admin
  service/  Fastify API (Node 24, TypeScript), Postgres via Drizzle, FFmpeg
  admin/    React + Vite + Ant Design dashboard, served by the service at /admin
```

One service runs everything: the public API the app reads, the admin API
behind a session cookie, resumable uploads (tus) and the admin's static
build. See "Architecture" below for why it is not split.

## Develop

Needs Node 24, Docker, and FFmpeg on the PATH (`brew install ffmpeg`).

```sh
cd backend
corepack pnpm install
cp .env.example .env            # set DB_PORT if 5432 is taken, and DATABASE_URL to match
docker compose up -d db         # Postgres 18
corepack pnpm --filter @mobilevid/service create-admin you@example.com 'a-long-password'
corepack pnpm dev               # API on :8080, admin with hot reload on :5173/admin/
```

Open http://localhost:5173/admin/ and sign in. The Android emulator reaches
the API at http://10.0.2.2:8080. The app uses https://mobilevid.tuanquynh.com
by default, so point it here with
`flutter run --dart-define=LIBRARY_URL=http://10.0.2.2:8080`, or set the
address in the app under Settings, Library address.

Checks: `pnpm check` (Biome), `pnpm typecheck`, `pnpm test` (Vitest).

After changing `service/src/db/schema.ts`, run
`corepack pnpm --filter @mobilevid/service db:generate` and commit the new
file in `service/drizzle/`. Migrations run when the service starts.

## Deploy on a VPS

```sh
cd backend
cp .env.example .env    # set POSTGRES_PASSWORD, DATABASE_URL, and COOKIE_SECRET (openssl rand -base64 48)
docker compose --profile prod up -d --build
docker compose exec app node_modules/.bin/tsx src/scripts/create-admin.ts you@example.com 'a-long-password'
```

The app listens on 127.0.0.1:8080 only. Put a TLS reverse proxy in front;
with Caddy the whole config is:

```
library.example.com {
  request_body max_size 4GB
  reverse_proxy 127.0.0.1:8080
}
```

Then build the app with `--dart-define=LIBRARY_URL=https://library.example.com`,
or set the address in the app under Settings, Library address. Android
allows plain HTTP only for 10.0.2.2 and localhost.

Data lives in two Docker volumes: `db` (Postgres) and `media` (uploads,
originals, frames, covers). Back up both.

## Production: mobilevid.tuanquynh.com

The live library runs without Docker on the VPS (root@103.176.179.210),
next to other sites behind its nginx:

| What                     | Where                                                                       |
| ------------------------ | --------------------------------------------------------------------------- |
| Code                     | `/www/mobilevid/app`, a link to `releases/<commit>` (the last two are kept) |
| Settings and secrets     | `/www/mobilevid/etc/env`, readable by root and the `mobilevid` user only    |
| Media                    | `/www/mobilevid/data`                                                       |
| Node 24, FFmpeg 7 static | `/www/mobilevid/node`, `/www/mobilevid/bin`                                 |
| Database                 | Postgres 12 from apt, localhost only, database and role `mobilevid`         |
| Service                  | systemd `mobilevid` (user `mobilevid`) on 127.0.0.1:4120                    |
| Web                      | nginx site `mobilevid.tuanquynh.com`, TLS by certbot                        |

Deploy the committed HEAD from a Mac with SSH access:

```sh
backend/deploy/deploy.sh            # code only
backend/deploy/deploy.sh --setup    # also the systemd unit and nginx site
```

Create an admin on the server (type the password yourself; it is not stored
anywhere else):

```sh
ssh -t root@103.176.179.210 'cd /www/mobilevid/app/service && set -a && . /www/mobilevid/etc/env && set +a && PATH=/www/mobilevid/node/bin:$PATH node_modules/.bin/tsx src/scripts/create-admin.ts you@example.com "a-long-password"'
```

Logs: `journalctl -u mobilevid -f`. Roll back: point `/www/mobilevid/app` at
the other folder in `releases/` and `systemctl restart mobilevid`.

## Architecture

- **One API, two route groups.** `/api/v1/*` is public and read-only: only
  published items. `/api/v1/admin/*` needs a signed-in admin. A separate
  admin backend would share the same database, files and models, doubling
  the work for nothing at this size. If the admin must sit behind a VPN,
  block `/admin` and `/api/v1/admin` at the proxy instead.
- **Uploads** use tus, so a dropped connection resumes. A finished upload
  becomes an item named by its upload id, then FFprobe reads its details
  and FFmpeg makes 12 cover candidates (videos) or a 200-bar waveform
  (sounds), a few at a time in the background. Items start as drafts.
- **Search** folds diacritics ("lac nhau" finds "Lạc nhau") over the title,
  file name, description and tags, with a trigram index in Postgres.
- **Files** are served with Range and ETag support, so previews seek and
  downloads resume. Covers carry a version in their URL and cache for good.
- **Sessions** are random tokens in a signed, httpOnly, SameSite=Lax cookie;
  the database keeps only their SHA-256. Passwords use Argon2id. Sign-in is
  rate limited.
- The catalog is public for now. An app key can be added later as a
  preHandler on the public routes.

## API

| Public                                                                                                 |                                                         |
| ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------- |
| `GET /api/v1/media?q=&kind=video\|audio&tags=a,b&sort=newest\|popular\|title\|duration&cursor=&limit=` | Published items, a page at a time                       |
| `GET /api/v1/media/:id`                                                                                | One item                                                |
| `GET /api/v1/media/:id/cover[?size=small]`                                                             | Cover, 960 or 320 px wide                               |
| `GET /api/v1/media/:id/preview`                                                                        | The file, inline, with Range                            |
| `GET /api/v1/media/:id/download`                                                                       | The file as an attachment, with Range; counts downloads |
| `GET /api/v1/tags`                                                                                     | Tags with their published item counts                   |

| Admin (session cookie)                                                    |                                                     |
| ------------------------------------------------------------------------- | --------------------------------------------------- |
| `POST /api/v1/admin/auth/login`, `POST …/logout`, `GET …/me`              | Sign-in                                             |
| `PATCH /api/v1/admin/auth/me` `{name, email, currentPassword?}`           | Own profile; a new email needs the current password |
| `POST /api/v1/admin/auth/password` `{currentPassword, newPassword}`       | New password; signs out the admin's other sessions  |
| `/api/v1/admin/uploads`                                                   | tus endpoint; metadata `filename`, `filetype`       |
| `GET /api/v1/admin/media`, `GET/PATCH/DELETE …/media/:id`                 | Manage items (`status` filter too)                  |
| `PUT …/media/:id/cover` `{frameId}`, `POST …/media/:id/cover` (multipart) | Cover from a frame or a picture                     |
| `POST …/media/:id/reprocess`                                              | Run FFmpeg again                                    |
| `POST …/media/bulk`                                                       | `publish`, `unpublish`, `delete`, `addTags`         |
| `GET/POST /api/v1/admin/tags`, `PATCH/DELETE …/tags/:id`                  | Manage tags                                         |
