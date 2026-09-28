# Server migrations

SQL for the self-hosted Meadow server (Postgres + PostGIS + PostgREST +
Better Auth). The server itself lives outside this repo, on sheepjet under
`services/meadow`; these files are kept here because the iOS client is what
depends on their shape.

## Applying

```sh
psql "$MEADOW_DATABASE_URL" -v ON_ERROR_STOP=1 -f 001_notifications.sql
```

Every migration is transactional and idempotent. Each opens with a preflight
block that raises if the schema it expects is not there, so a wrong database
fails on the first statement rather than leaving a half-built feature behind.

## Verifying before you touch production

These were developed and tested against a scratch Postgres, which is worth
repeating after any edit:

```sh
docker run -d --name meadowpg -e POSTGRES_PASSWORD=x -p 55432:5432 postgres:16
# load a stand-in for the tables the client already reads, then:
docker exec -i meadowpg psql -U postgres -v ON_ERROR_STOP=1 < docs/sql/001_notifications.sql
```

## 001_notifications.sql

In-app notifications: the `notification_events` table, the collapsed
`notifications` view the app reads, triggers that file events from likes,
comments, reposts, follows and pickups, and the two RPCs for marking read.

Two values need checking against your setup before the first run — both are
called out at the top of the file and isolated to one place each:

1. `meadow_current_user_id()` — how the caller is read from the JWT.
2. `meadow_grant_role` — the role PostgREST authenticates as.

Verified behaviour: collapse per subject, self-notifications suppressed,
blocked users in either direction suppressed, unlike-and-relike counted once,
growth milestones only on the crossing, a new event reviving an already-read
row, per-user isolation, and anonymous reads returning empty rather than
erroring.

**Not covered here:** push. These notifications are in-app only. APNs needs
the paid Apple Developer Program and a fan-out job that reads the same
`notification_events` rows.

## 005_seed_distance.sql

The distance tiers on the server: `nearby_seeds(lat, lon, radius)` wraps
`nearby_seeds_v2` and nulls the track and message beyond 80 m (yours and
collected seeds excepted), and `collect_seed(seed_id, lat, lon)` replaces the
plain insert into `collections`, refusing beyond 50 m (`MW001`), expired
(`MW002`) and your own seed (`MW003`). The radii mirror `GameRules`.

Verified against a scratch `postgis/postgis:16-3.4` with a stand-in
`nearby_seeds_v2`: rows at 100 m come back with no track, a collected one at
100 m keeps its track, collects at 0 m and 30 m succeed, a repeat returns
`already_collected`, and far, expired, own and missing seeds raise their codes.
Applying twice is clean.

**Follow-up:** once old builds are gone, `revoke insert on public.collections`
from the PostgREST role so the checks cannot be walked around.
