# Analytics

How Meadow measures its own use, what it refuses to collect, and why that line
is where it is.

**Status:** client shipped; the server table is `services/meadow/sql/018_analytics.sql` in sheepjet (the draft below was never applied). No dashboard yet — query with SQL.

---

## The short version

| | |
|---|---|
| Where the data goes | Meadow's own Postgres, on your Mac mini. Nowhere else. |
| Third-party SDKs | None. |
| Advertising identifiers | None. No IDFA, no SKAdNetwork. |
| Location in analytics | Never. The database rejects it. |
| Free text in analytics | Never. The database rejects it. |
| Opt-out | Settings → Privacy → Share usage data. On by default, disclosed in the Settings footer and the privacy policy. Not called "anonymous": signed-in rows carry `user_id`. |
| Country | Not sent by the app. The owner dashboard derives a country from the Better Auth session IP on the server (sheepjet `044_dashboard_role.sql`). Declared as Coarse Location, Analytics, linked. |
| App Privacy label | `docs/review-readiness/app-privacy-label.md`. Change it in the same release as any change here. |
| Retention | 180 days of raw events. `meadow_purge_analytics(180)` deletes older ones; the owner runs it by hand or from a cron. |

Files: `docs/sql/003_analytics.sql`, `Meadow/Services/Analytics.swift`.

---

## 1. Most of what you want needs no tracking

This is the important idea and it is easy to skip past.

You asked how many seeds people plant and collect, and how often. **That is
already in the database.** Every seed is a row in `seeds` with a timestamp and
a planter. Every collection is a row in `collections`. Counting them is a
`group by`, not a tracking system.

`003_analytics.sql` builds those answers as views over the tables you already
have:

| View | Answers |
|---|---|
| `metrics_daily_activity` | Seeds planted and collected per day, and by how many distinct people. |
| `metrics_weekly_allowance_use` | How many of the 10 weekly drops each person actually uses. |
| `metrics_seed_reach` | What share of planted seeds anybody ever found. |

Data you already hold, for a reason the product requires, costs nothing extra
to analyse and cannot leak something you never collected. **Prefer a view over
an event every single time both would work.**

Events exist only for what leaves no trace: a screen that was opened, a filter
that was used, a sign-up that was abandoned on step 4.

---

## 2. What the schema enforces

Policy written in a document gets violated. These are enforced by Postgres, so
a future change cannot quietly break them:

1. **Only allow-listed event names.** `analytics_events.name` is a foreign key
   onto `analytics_event_names`. An event that is not in that table is
   rejected. Adding one means writing a migration, which makes the decision
   visible.
2. **No location.** A trigger rejects any property key matching
   `lat|lon|lng|coord|geo|place|address|postal`. Meadow knows where everybody
   is standing. That is exactly why it must not reach an analytics row.
3. **No free text.** Property values must be a boolean, a number, or a string
   of 64 characters or less, and the object must be flat with at most 8 keys.
   A note, a search query or a song title does not fit.
4. **Insert-only for clients.** Row-level security lets a signed-in person
   write rows attributed to themselves and read nothing at all.
5. **Deletion cascades.** `on delete cascade` from `profiles`. Deleting an
   account deletes its events, which is what makes the privacy policy true.

All five were tested against a scratch Postgres before this shipped. Re-test
after any edit — the README in `docs/sql/` has the docker one-liner.

---

## 3. What you are allowed to collect

Not legal advice. This is the reasoning behind the design; a lawyer should
confirm it before the beta widens beyond friends.

### Canada — PIPEDA

You are in Toronto and your first users will be. PIPEDA governs personal
information collected in the course of commercial activity.

- **Consent.** PIPEDA accepts *implied* consent for collection that a
  reasonable person would consider appropriate, where the information is not
  sensitive. First-party product analytics with no profiling is the standard
  example. Implied consent requires that you actually tell people, which is
  what the Settings footer and the privacy policy do.
- **Sensitive information.** Precise location **is** sensitive, and it
  attracts a higher standard. This is the single strongest argument for the
  rule that no coordinate ever enters an analytics row.
- **Limiting collection.** Collect only what is needed for the stated purpose.
  The allow-list is that limit, written down and enforced.
- **Access and deletion.** A person may ask what you hold and ask you to
  delete it. Account deletion already cascades; an access request is a query
  on `user_id`.

### Europe — GDPR

If one person in the EU installs the beta, GDPR applies to them.

- First-party analytics with no profiling and no sharing is usually run under
  **legitimate interest**, not consent, which is why there is no cookie-banner
  equivalent here.
- Legitimate interest requires a balancing test you can show, an opt-out, and
  transparency. The opt-out exists in Settings. Write the balancing test down
  before you market outside Canada.
- **Caveat worth taking seriously:** some regulators treat any non-essential
  analytics on a device as requiring consent under the ePrivacy Directive,
  separately from GDPR. If EU users become a real segment rather than an
  accident, switch the toggle to default-off there.

### Apple

- **App Tracking Transparency is not required here.** ATT covers data linked
  to a person *and shared with another company*, or joined with data from one.
  Nothing here leaves your server. Do not add an SDK without revisiting this.
- **Privacy nutrition labels are required.** In App Store Connect declare
  *Product Interaction*, linked to identity, **not** used for tracking, plus
  *Coarse Location* for the session-IP country. Meadow also separately
  collects precise location for the product itself, which must be declared
  too. The full answer set is `docs/review-readiness/app-privacy-label.md`.
- **Guideline 5.1.1(v)** — account deletion must delete the data. It does.

### Children

Meadow has no age gate. If you ever market to under-13s, COPPA and Apple's
Kids Category rules change all of the above. Do not, for now.

---

## 4. The event list

See `analytics_event_names` in the migration for the authoritative list with
descriptions. Grouped by what each group is for:

| Group | Events | Why |
|---|---|---|
| Lifecycle | `app_opened`, `session_started` | How often the app gets used at all. |
| Onboarding | `onboarding_started`, `onboarding_tour_done`, `onboarding_step_shown`, `onboarding_abandoned`, `account_created` | Where people give up before they have an account. The highest-value report in a beta. |
| Permissions | `location_prompt_shown`, `location_result`, `notifications_result` | A refusal makes Meadow nearly useless for that person. You need the rate. |
| Core loop | `plant_opened`, `plant_abandoned`, `plant_blocked_no_drops`, `collect_attempt` | The *failures*. Successes are already rows in `seeds` and `collections`. |
| Features | `screen_viewed`, `map_look_changed`, `genre_filter_used`, `quests_opened`, `stats_opened`, `garden_filter_used`, `garden_search_used`, `feed_scope_changed`, `feed_room_widened`, `feed_search_used`, `post_composed`, `profile_edited`, `preview_played`, `external_music_opened` | The "what is nobody using" list. |
| Safety | `moderation_action` | Volume only. Never the subject, never the reason text. |

---

## 5. What is wired up, and what is not

The service and the schema are complete. Call sites are partial — instrumenting
every screen is mechanical work best done when you next touch each one.

**Wired now:**

- `app_opened`, `session_started` — `AppModel.start()`
- `screen_viewed` — tab changes in `RootView`
- `collect_attempt` (with outcome) — `AppModel.collect`
- `plant_blocked_no_drops` — `AppModel.plantSeed`
- `genre_filter_used`, `quests_opened` — `ExploreMapView`
- `stats_opened` — `MyProfileView`

**Still to add** — each is a one-line `model.analytics.log(...)` at the point
the thing happens:

- The whole onboarding group. This is the most valuable gap; do it first.
- `location_result` / `notifications_result` in the permission callbacks.
- `plant_opened` / `plant_abandoned` in `DropSeedSheet`.
- `map_look_changed`, `garden_filter_used`, `garden_search_used`,
  `feed_scope_changed`, `feed_room_widened`, `feed_search_used`,
  `post_composed`, `profile_edited`, `preview_played`,
  `external_music_opened`, `moderation_action`.

An event with no call site is harmless: the allow-list row simply never gets
used.

---

## 6. Reading the data

No dashboard yet. Until the volume justifies one, `psql` is faster to write
than a web app is to build and secure.

```sh
psql "$MEADOW_DATABASE_URL"
```

```sql
-- Are people coming back?
select * from analytics_daily_active limit 14;

-- The core loop, from the product tables, no events involved.
select * from metrics_daily_activity limit 14;

-- Is the city dense enough for a planted seed to be found?
select * from metrics_seed_reach;

-- What is nobody using? Ascending, so the dead features surface first.
select name, sum(events) as events, max(people) as people
from analytics_event_volume
group by name order by events asc;

-- Where do people give up before making an account?
select * from analytics_onboarding_funnel;
select * from analytics_signup_dropoff;

-- Does the 5-a-week limit bind, or does nobody reach it?
select seeds_planted, count(*) as people
from metrics_weekly_allowance_use group by 1 order by 1;
```

### Retention

Add to cron on the mini:

```
30 4 * * *  psql "$MEADOW_DATABASE_URL" -c "select public.meadow_purge_analytics(180);"
```

Raw events older than 180 days are deleted. The views read the raw table, so
anything you want to keep beyond that has to be exported into a summary table
first. That is a deliberate trade: a per-person event log that grows for ever
is a liability that gets worse every day it exists.

---

## 7. Before the beta goes out

- [ ] Apply `003_analytics.sql` to production. Set `meadow_grant_role` first.
- [ ] Confirm the grant worked: a signed-in device should insert, and a
      `select` from the app's role should be refused.
- [ ] Add the cron line above.
- [ ] Fill in the App Store Connect privacy labels (section 3).
- [ ] Publish the privacy policy. It is currently linked and does not exist,
      which is an App Store rejection on Guideline 3.1.2 regardless of
      analytics.
- [ ] Instrument the onboarding group (section 5).
