# Getting Meadow's API into production on sheepjet

**The headline: it is already built and already running.** This is not a
greenfield deployment. What is missing is public exposure, durability and
release hygiene.

## Progress

| Phase | Status |
|---|---|
| 0 — commit the live auth code, track `services/hearth/` | ✅ done 7 Sep |
| 1 — public ingress, loopback binds, iOS on HTTPS | ✅ done 7 Sep |
| 2 — backups | ✅ nightly 03:30, restore tested. **Off-machine copy still outstanding** |
| 3 — reboot survival | ✅ auto-login + Docker autostart, reboot verified |
| 4 — capacity (disk, Docker memory, native arm64 PostGIS) | ⬜ outstanding |
| 5 — the activity/place schema | ✅ `002_activity.sql` applied 7 Sep. Swift side outstanding |
| 6 — email verification, rate limiting, Terms/Privacy pages | ⬜ outstanding |
| 7 — CI health gate, pre-deploy dump | ⬜ outstanding |

Migrations now run automatically on every deploy via `services/meadow/migrate.sh`,
tracked in a `schema_migrations` ledger.

**Verified on the box, 7 September 2026:**

| Container | Image | Up | Port |
|---|---|---|---|
| `meadow-db` | `postgis/postgis:16-3.4` | 4 days, healthy | internal only ✅ |
| `meadow-api` | `postgrest/postgrest:v12.2.3` | 4 days | 3310 |
| `meadow-auth` | local build — Better Auth 1.4.21 + Hono | 3 days, healthy | 3311 |

PostgreSQL 16.4, PostGIS 3.4.3. Row-level security **on** for `profiles`,
`seeds`, `collections`, `seed_likes`, `seed_comments`, `follows`. Anonymous
reads work; anonymous writes return 401 before reaching the database. The
GitHub Actions self-hosted runner is installed and running. The Cloudflare
tunnel is up with 12 routes.

**Mac mini M4, 24 GiB, macOS 15.6.1, arm64.**

---

## ⛔ Stop — two things will break the server on your next `git push`

Both are in `~/personal/sheepjet`, and CI deploys with `rsync --delete`.

### 1. The code that is running is not committed

Five files are modified locally and **already live inside the running
container** — I verified the container has them:

- `auth/src/auth.js` — transactional mail, `requireEmailVerification`
- `auth/src/server.js` — **`DELETE /account`**, the App Store 5.1.1(v)
  requirement
- `compose.yaml`, `.env.example`, `docs/server-operations.md`

Pushing `master` today rsyncs the **old committed versions** over the server and
rebuilds the auth image **without account deletion and without email
verification.**

### 2. `services/hearth/` is untracked but deployed

Hearth is running, its compose files are on the server, and none of them are in
git. `rsync --delete` will remove `~/sheepjet/services/hearth/` on the next CI
run. The containers survive; the files that manage them do not.

**Do this first, before anything else in this document:**

```bash
cd ~/personal/sheepjet
git add services/meadow/auth/src/auth.js services/meadow/auth/src/server.js \
        services/meadow/compose.yaml services/meadow/.env.example \
        docs/server-operations.md
git add services/hearth/          # check .env is gitignored first
git status                        # confirm no .env or secret is staged
git commit -m "chore: commit live meadow auth changes and hearth service files"
```

Also worth knowing: the server's `~/sheepjet/.git` is stale (rsync excludes
`.git/`), so `git log` on the box tells you nothing about what is deployed.

---

## Phase 1 — public ingress

The only thing standing between today and a working production API.

### 1.1 Add two tunnel routes

The tunnel is **token-based and dashboard-managed** — `~/.cloudflared/` is
empty, there is no local ingress file to edit. Routes are added in the
Cloudflare Zero Trust dashboard (Networks → Tunnels → `macmini` → Public
Hostnames) or via the CF API.

| Hostname | Service |
|---|---|
| `meadow-api.sheepjet.net` | `http://localhost:3310` |
| `meadow-auth.sheepjet.net` | `http://localhost:3311` |

**Do not put a Cloudflare Access policy on either.** Access requires an
interactive browser login and an iOS app cannot complete it. Access stays on
`sheepjet.net` and `ssh.sheepjet.net` only.

### 1.2 Fix the auth service's own idea of where it lives

In `~/sheepjet/services/meadow/.env`:

```
PUBLIC_AUTH_URL=https://meadow-auth.sheepjet.net
TRUSTED_ORIGINS=https://meadow-auth.sheepjet.net,https://meadow-api.sheepjet.net
```

Both are wrong today (`localhost:3311`, empty). Better Auth uses them for
callbacks and for the links inside verification emails — leave them and
verification emails will point at localhost.

### 1.3 Stop binding to the whole LAN

`compose.yaml` publishes `3310` and `3311` on `0.0.0.0`, and the host firewall
is **off**, so any device on your network can read `profiles` unauthenticated
today. Once the tunnel fronts them, bind to loopback:

```yaml
ports:
  - "127.0.0.1:3310:3000"   # meadow-api
  - "127.0.0.1:3311:3311"   # meadow-auth
```

`cloudflared` runs on the host and reaches `localhost` fine.

### 1.4 Point the app at it

`Meadow/Meadow/Services/MeadowAuth.swift`:

```swift
static let apiURL  = "https://meadow-api.sheepjet.net"
static let authURL = "https://meadow-auth.sheepjet.net"
```

Then delete `NSAllowsLocalNetworking` from `Info.plist` — App Transport
Security's local exception does not cover a shipped app talking to a private
IP, and leaving it in invites a 5.1.2 question at review.

### 1.5 Flip the default

`AppModel.Settings.usesSupabase` defaults to **false**, so the shipped app uses
the mock. Once the server is live this must default to **true**, and the
Settings → Backend section should be removed from release builds entirely — it
currently ships developer instructions to end users.

---

## Phase 2 — durability

**There are no backups of anything.** No cron, no LaunchAgent, no Time Machine
destination. `meadow_meadow-db-data` and `meadow_meadow-media` exist on one
internal SSD with no copy anywhere.

This is the highest-risk item in this document. Do it before you have users.

### 2.1 Nightly dump

`~/sheepjet/scripts/backup-meadow.sh`:

```bash
#!/bin/bash
set -euo pipefail
DOCKER=/opt/homebrew/bin/docker
OUT="$HOME/backups/meadow"
mkdir -p "$OUT"
STAMP=$(date +%Y%m%d-%H%M%S)

"$DOCKER" exec meadow-db pg_dump -U meadow -Fc meadow \
  > "$OUT/meadow-$STAMP.dump"

"$DOCKER" run --rm \
  -v meadow_meadow-media:/media:ro -v "$OUT":/backup \
  alpine tar czf "/backup/media-$STAMP.tar.gz" -C /media .

find "$OUT" -name '*.dump'   -mtime +14 -delete
find "$OUT" -name '*.tar.gz' -mtime +14 -delete
```

Absolute paths matter: non-interactive SSH and launchd get
`/usr/bin:/bin:/usr/sbin:/sbin` with no Homebrew. The existing deploy scripts
already work around this the same way.

Schedule as a **user LaunchAgent** (`~/Library/LaunchAgents/`) — you have no
passwordless sudo, so a LaunchDaemon means sitting at the machine.

### 2.2 Get a copy off the machine

A backup on the same disk as the database is not a backup. Cheapest options, in
order: a Cloudflare R2 bucket via `rclone` (a few cents a month at this size),
or an external drive with a Time Machine destination. **Do one of them.**

### 2.3 Practise the restore

Untested backups are folklore. Restore a dump into a scratch container and
confirm the row counts before you rely on it.

---

## Phase 3 — availability

### The reboot problem

`pmset` says `autorestart 1` — the mini reboots after power loss. But:

- **Docker Desktop has `AutoStart = False`** and is a GUI app.
- The GitHub Actions runner is a **LaunchAgent**, so it also needs a GUI
  session.

So a power cut brings the machine back with **no containers and no CI**, and
`restart: unless-stopped` cannot help because the daemon never starts. Uptime is
28 days, so this has not been tested recently.

Fix, in order of preference:

1. Enable **automatic login** for `denisnadarevic` (System Settings → Users &
   Groups) *and* turn on Docker Desktop's "Start Docker Desktop when you sign
   in". Needs a human at the machine once.
2. Or move off Docker Desktop to **Colima** — already installed via Homebrew,
   headless, runs as a user service, no GUI dependency. This is the more
   correct answer long-term and the bigger change.

Whichever you choose, **test it**: `sudo shutdown -r now`, then verify the
containers come back without you logging in.

### Health checks

`meadow-auth` has a healthcheck; `meadow-api` does not. Add one so a wedged
PostgREST restarts itself:

```yaml
healthcheck:
  test: ["CMD", "wget", "-qO-", "http://localhost:3000/"]
  interval: 30s
  timeout: 5s
  retries: 3
```

---

## Phase 4 — capacity

| Constraint | Now | Action |
|---|---|---|
| **Disk** | 16 GiB free of 228 — **92% full** | `docker system prune -a` reclaims ~13 GB. `~/minecraft-atmons10-data` is 17 GB. |
| **Docker VM memory** | 6144 MiB, of which **Minecraft holds 4.27 GiB at 279% CPU** | ~1.3 GiB headroom for a production API. The host has 24 GiB — raise the VM to 12 GiB, or cap/stop Minecraft. |
| **PostGIS architecture** | `postgis/postgis:16-3.4` is **amd64 running under Rosetta on an M4** | Swap to `imresamu/postgis:16-3.4` (native arm64 multi-arch). Same data volume, no migration. Irrelevant at 16 MB and one seed; not irrelevant under write load. |

Minecraft is the single biggest resource risk to Meadow on this box, and it is
also the least important workload on it. Decide that now rather than during an
incident.

---

## Phase 5 — the schema the app is waiting for

The app has already been written against these; the server has not caught up.
`PostgRESTBackend` currently returns empty arrays for all of them.

| # | What | Why |
|---|---|---|
| 1 | **`activity` table** + `created_at DESC` index, plus follow and place views | The entire feed, post detail, profile lanes and search are server stubs today |
| 2 | **`place_ids TEXT[]`** with a GIN index, and `place_name`, on both `seeds` and `activity` | Rooms are stamped client-side already; without the column the community feed cannot be scoped server-side |
| 3 | **`latitude` / `longitude` on posts** | A written post currently has no location at all, so it belongs to no room |
| 4 | **`is_premium BOOLEAN`** on `profiles` | The + badge can never render on a real profile without it |
| 5 | **`favorite_track JSONB`** on `profiles` | Chosen during signup, silently dropped on every server round trip |
| 6 | **Media upload endpoint** + swap `AppModel.media` to `RemoteProfileMediaStore` | Avatars and banners currently never leave the device — your photo means nothing to anyone else |
| 7 | Server-side **collect validation** (distance, expiry, own-seed) | Built in `005_seed_distance.sql` (`collect_seed` refuses beyond 50 m, expired, own seed). Follow-up: revoke direct inserts on `collections` once old builds are gone |
| 8 | **Server-side redaction** of unrevealed seed metadata | Built in `005_seed_distance.sql`: `nearby_seeds` nulls track and message beyond the 50 m reveal ring (80 m in 0.2.0) |

Items 1–3 are the big one and should land together. Item 7 matters the moment
anyone has a reason to cheat.

---

## Phase 6 — security and compliance

- **Email verification is active.** Google Workspace SMTP is deployed with
  `MAIL_FROM`, `SMTP_USER`, and `SMTP_APP_PASSWORD`; the credential is loaded
  from a mode-600 file outside the repository. `mailEnabled === true`, so new
  accounts must verify their email address.
- **Password reset does not exist** in the app at all. Better Auth supports it;
  the iOS client has no screen for it.
- **Rate limiting: none.** Cloudflare WAF rules on the two new hostnames are the
  natural place — free tier covers this.
- **Host firewall is off.** Less urgent once you bind to loopback (1.3), but
  turn it on.
- **Terms and Privacy pages do not exist.** The paywall already links
  `sheepjet.net/meadow/terms` and `/privacy`. **This is an App Store 3.1.2
  rejection**, and the `sheepjet-home` Nuxt app on port 3300 is the obvious
  place to serve them.
- **No log rotation.** `/Library/Logs/com.cloudflare.cloudflared.err.log` grows
  unbounded.
- Keep `better-auth` and `@better-auth/cli` pinned to **exactly `1.4.21`**. They
  are pinned deliberately — a caret range produced a schema the library rejects
  at insert time, and the migration runs from the same install as the runtime on
  every container start.

---

## Phase 7 — CI

The workflow already exists and works: push to `master` → self-hosted runner →
`rsync --delete` → `scripts/deploy-on-macmini.sh`. Two improvements once the
hygiene problems above are fixed:

1. **A health gate.** After deploy, `curl -fsS https://meadow-auth.sheepjet.net/health`
   and fail the job if it doesn't answer. A green deploy that left the API down
   is worse than a red one.
2. **A dump before deploy.** Run `backup-meadow.sh` as the first step of the
   meadow stage, so a bad migration has something to go back to.

Optionally, split Meadow into its own workflow with `paths: services/meadow/**`
so an iOS-only commit doesn't rebuild the auth image.

---

## Do this in this order

1. **Commit the live auth code and track `services/hearth/`.** Nothing else is
   safe until this is done. *(minutes)*
2. **Backups** — script, LaunchAgent, off-machine copy, tested restore.
   *(an evening)*
3. **Reboot survival** — auto-login plus Docker autostart, then actually
   reboot and check. *(an evening)*
4. **Two tunnel routes + `PUBLIC_AUTH_URL` + loopback binds + the iOS URLs.**
   This is the moment it becomes a real API. *(an evening)*
5. **Email verification and rate limiting.** *(an evening)*
6. **The activity/place schema (Phase 5, items 1–3).** The big one — this is
   what makes the social half of the app real. *(a weekend)*
7. Media uploads, `is_premium`, `favorite_track`, server-side collect
   validation.
8. Native arm64 PostGIS, Minecraft memory decision, disk cleanup.

Steps 1–4 are what stand between "running on my desk" and "an API my app talks
to". Everything after that is hardening.

---

## One structural caveat

Every one of your services — Meadow, hearth, Jellyfin, Minecraft, the dashboard
and the CI runner — shares **one M4 mini, one Docker VM, one 228 GB SSD, one
residential connection**. That is completely fine for a beta and for the first
few hundred users, and it is the right call given what it costs.

It stops being fine the moment Meadow has paying subscribers, because a
subscriber who cannot open the app during a Toronto power cut is a refund and a
one-star review. The honest plan is: **run it here until Meadow has revenue,
then move Postgres to a managed host and keep the mini for everything else.**
Three subscribers cover the Apple Developer membership; about forty would cover
a managed database.
