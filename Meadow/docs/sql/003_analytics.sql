-- Meadow — product analytics
-- =============================================================================
-- An insert-only event table, the guards that keep personal data out of it, the
-- rollup views the dashboard reads, and a retention job. Idempotent and
-- transactional: safe to run more than once, and it applies whole or not at all.
--
--   psql "$MEADOW_DATABASE_URL" -v ON_ERROR_STOP=1 -f 003_analytics.sql
--
-- -----------------------------------------------------------------------------
-- WHAT THIS IS FOR, AND WHAT IT DELIBERATELY IS NOT
-- -----------------------------------------------------------------------------
--
-- The question being answered is "which parts of Meadow do people use, and
-- which do they ignore". That is a product question, not an advertising one.
-- Nothing here profiles a person, targets anybody, or leaves this server.
--
-- **Most of what you want to know needs no event tracking at all.** How many
-- seeds were planted, by how many people, how often, where they grew: all of
-- that is already in `seeds` and `collections`, recorded because the product
-- needs it. Section 6 builds those answers as views over the tables you
-- already have. Querying data you already hold is free, and it cannot leak
-- something you never collected.
--
-- Events are only for the things that leave no trace in the product tables:
-- a screen that was opened, a filter that was used, an onboarding step that
-- was abandoned. That is the whole justification for this table, and it is why
-- the allow-list in section 2 is short.
--
-- -----------------------------------------------------------------------------
-- THE RULES THIS SCHEMA ENFORCES MECHANICALLY
-- -----------------------------------------------------------------------------
--
-- Policy in a document gets violated. These are enforced by the database:
--
-- 1. **Only known event names.** `analytics_event_names` is an allow-list and
--    the table has a foreign key to it. A typo or an invented event is
--    rejected, so the taxonomy cannot rot.
-- 2. **No free text.** `props` must be a flat object, at most 8 keys, and
--    every value must be a boolean, a number, or a string of 64 characters or
--    less. A note, a search query or a song title cannot fit and cannot be
--    stored by accident.
-- 3. **No coordinates.** A trigger rejects any prop key that looks like a
--    location. Meadow knows where everybody is standing; that must not end up
--    in an analytics row.
-- 4. **Insert-only for clients.** RLS lets a signed-in person add their own
--    rows and read nothing, not even their own. Reading is for the owner role.
-- 5. **Deletion cascades.** Delete an account and its events go with it. This
--    is what makes the deletion promise in the privacy policy true.
--
-- -----------------------------------------------------------------------------
-- TWO THINGS TO CHECK BEFORE RUNNING
-- -----------------------------------------------------------------------------
--
-- 1. `meadow_current_user_id()` — created by 001_notifications.sql. This file
--    reuses it and does not redefine it.
-- 2. `meadow_grant_role` at the bottom names the role PostgREST authenticates
--    as. Set it to yours, exactly as in 001.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Preflight. Fail loudly and early rather than leaving half a feature behind.
-- -----------------------------------------------------------------------------
do $$
declare
  missing text[] := '{}';
  required text[] := array['profiles', 'seeds', 'collections'];
  t text;
begin
  foreach t in array required loop
    if to_regclass('public.' || t) is null then
      missing := missing || t;
    end if;
  end loop;

  if array_length(missing, 1) > 0 then
    raise exception
      'Cannot apply analytics: missing table(s): %. This migration expects the schema the iOS client already reads.',
      array_to_string(missing, ', ');
  end if;

  if to_regprocedure('public.meadow_current_user_id()') is null then
    raise exception
      'Cannot apply analytics: meadow_current_user_id() is missing. Apply 001_notifications.sql first.';
  end if;
end $$;

-- =============================================================================
-- 1. Sessions
-- =============================================================================
-- A session id groups the events of one visit to the app. It is generated on
-- the device, it changes every launch, and it is never stored anywhere else.
-- It exists so "people who opened the genre filter also opened quests" is
-- answerable without joining on a person.

-- =============================================================================
-- 2. The event allow-list
-- =============================================================================
-- Adding an event means adding a row here first. That is the point: it forces
-- the decision "is this worth recording about a person" to happen once,
-- visibly, in a migration, rather than silently in a view controller.

create table if not exists public.analytics_event_names (
  name         text primary key,
  description  text not null,
  added_at     timestamptz not null default now()
);

comment on table public.analytics_event_names is
  'Allow-list of permitted analytics event names. The events table has a FK to this.';

insert into public.analytics_event_names (name, description) values
  -- Lifecycle. Answers "how many people use this at all, and how often".
  ('app_opened',            'App came to the foreground.'),
  ('session_started',       'A new session id was issued.'),

  -- Onboarding funnel. The one place where knowing *where* people give up
  -- pays for itself immediately.
  ('onboarding_started',    'Welcome screen shown.'),
  ('onboarding_tour_done',  'Finished or skipped the four-scene tour.'),
  ('onboarding_step_shown', 'A sign-up step was displayed. Prop: step (1-6).'),
  ('onboarding_abandoned',  'App backgrounded mid-signup. Prop: step.'),
  ('account_created',       'Sign-up completed.'),

  -- Permissions. These decide whether the product works at all for a person,
  -- so a refusal rate is worth more than most feature counts.
  ('location_prompt_shown', 'A location permission prompt was shown. Prop: level.'),
  ('location_result',       'Outcome of a location prompt. Props: level, granted.'),
  ('notifications_result',  'Outcome of the notification prompt. Prop: granted.'),

  -- The core loop. The counts live in `seeds` and `collections`; these record
  -- the *attempts and failures*, which those tables cannot show.
  ('plant_opened',          'The plant flow was opened.'),
  ('plant_abandoned',       'The plant flow was closed without planting. Prop: step.'),
  ('plant_blocked_no_drops','Planting refused: weekly allowance spent.'),
  ('collect_attempt',       'A manual collect was attempted. Props: outcome.'),

  -- Features that leave no trace in the product tables. This is the list that
  -- answers "what is nobody using".
  ('screen_viewed',         'A screen was opened. Prop: screen.'),
  ('map_look_changed',      'Map style changed. Prop: look.'),
  ('genre_filter_used',     'The Explore genre filter was applied.'),
  ('quests_opened',         'The quest board was opened.'),
  ('stats_opened',          'The statistics screen was opened.'),
  ('garden_filter_used',    'A garden sort or filter was applied. Prop: facet.'),
  ('garden_search_used',    'The garden search returned. Prop: had_results.'),
  ('feed_scope_changed',    'Feed scope switched. Prop: scope.'),
  ('feed_room_widened',     'The room was widened. Prop: level.'),
  ('feed_search_used',      'Feed search returned. Prop: had_results.'),
  ('post_composed',         'A post was sent. Props: has_media, has_seed.'),
  ('profile_edited',        'Profile changes were saved. Prop: fields.'),
  ('preview_played',        'A 30-second preview started. Prop: surface.'),
  ('external_music_opened', 'Open in Apple Music was pressed.'),

  -- Safety. Volume only, never the subject and never the reason text.
  ('moderation_action',     'Block, mute or report. Prop: action.')
on conflict (name) do update set description = excluded.description;

-- =============================================================================
-- 3. The events table
-- =============================================================================

create table if not exists public.analytics_events (
  id            bigint generated always as identity primary key,

  -- Null for events before sign-up: the onboarding funnel is the main reason
  -- this column is nullable. `on delete cascade` is what makes account
  -- deletion actually delete.
  user_id       uuid references public.profiles(id) on delete cascade,

  -- One launch of the app. Generated on the device, never reused.
  session_id    uuid not null,

  name          text not null references public.analytics_event_names(name),
  props         jsonb not null default '{}'::jsonb,

  -- Build identification, so a regression can be pinned to a release. The
  -- OS *major* version only: the full string is close to a fingerprint.
  app_version   text not null,
  os_major      smallint,

  -- When it happened on the device, and when it arrived. Both, because a
  -- phone can be offline for a day and a phone's clock can be wrong.
  occurred_at   timestamptz not null,
  received_at   timestamptz not null default now(),

  constraint analytics_events_props_is_object
    check (jsonb_typeof(props) = 'object'),

  -- A device with a wrong clock, or a replayed batch, must not be able to
  -- write history. Anything outside this window is clamped by the client and
  -- rejected here.
  constraint analytics_events_occurred_sane
    check (occurred_at > timestamptz '2026-01-01'
           and occurred_at < received_at + interval '1 day')
);

comment on table public.analytics_events is
  'Insert-only product analytics. No free text, no coordinates, no third party. See 003_analytics.sql.';

create index if not exists analytics_events_name_time_idx
  on public.analytics_events (name, occurred_at desc);
create index if not exists analytics_events_time_idx
  on public.analytics_events (occurred_at desc);
create index if not exists analytics_events_user_idx
  on public.analytics_events (user_id, occurred_at desc)
  where user_id is not null;
create index if not exists analytics_events_session_idx
  on public.analytics_events (session_id);

-- -----------------------------------------------------------------------------
-- 3a. The shape guard.
-- -----------------------------------------------------------------------------
-- This is the rule that stops the table becoming a place personal data ends up
-- by accident. A check constraint cannot iterate a jsonb object, so it is a
-- trigger.

create or replace function public.meadow_analytics_check_props()
returns trigger
language plpgsql
as $$
declare
  k text;
  v jsonb;
  n int := 0;
begin
  for k, v in select * from jsonb_each(new.props) loop
    n := n + 1;

    if n > 8 then
      raise exception 'analytics props: at most 8 keys (event %)', new.name
        using errcode = 'check_violation';
    end if;

    -- Anything that could carry a coordinate. Meadow knows where everyone is
    -- standing; that must never be an analytics property.
    if k ~* '(lat|lon|lng|coord|geo|place|address|postal)' then
      raise exception 'analytics props: key % looks like a location (event %)', k, new.name
        using errcode = 'check_violation';
    end if;

    if jsonb_typeof(v) = 'object' or jsonb_typeof(v) = 'array' then
      raise exception 'analytics props: % must be flat, got % (event %)', k, jsonb_typeof(v), new.name
        using errcode = 'check_violation';
    end if;

    -- 64 characters holds an enum case or a short flag. It does not hold a
    -- note, a search query, a song title or a handle.
    if jsonb_typeof(v) = 'string' and length(v #>> '{}') > 64 then
      raise exception 'analytics props: % is longer than 64 characters (event %)', k, new.name
        using errcode = 'check_violation';
    end if;
  end loop;

  return new;
end $$;

drop trigger if exists analytics_events_props_guard on public.analytics_events;
create trigger analytics_events_props_guard
  before insert or update on public.analytics_events
  for each row execute function public.meadow_analytics_check_props();

-- =============================================================================
-- 4. Row-level security
-- =============================================================================
-- Clients may add their own rows and read nothing. Not even their own: there
-- is no screen in the app that displays analytics, so read access would be
-- capability nobody needs. Reading is done by the owner, out of band.

alter table public.analytics_events enable row level security;
alter table public.analytics_event_names enable row level security;

drop policy if exists analytics_events_insert_self on public.analytics_events;
create policy analytics_events_insert_self
  on public.analytics_events
  for insert
  with check (
    -- A signed-in person may only write rows attributed to themselves.
    -- Pre-account events carry a null user_id and are allowed from anyone,
    -- which is what makes the onboarding funnel measurable.
    user_id is null or user_id = public.meadow_current_user_id()
  );

drop policy if exists analytics_names_read on public.analytics_event_names;
create policy analytics_names_read
  on public.analytics_event_names
  for select
  using (true);

-- =============================================================================
-- 5. Rollups
-- =============================================================================
-- What a dashboard reads. Plain views, not materialised: at beta volume the
-- raw table is small, and a stale number is worse than a slow one.

create or replace view public.analytics_daily_active as
select
  date_trunc('day', occurred_at)::date as day,
  count(distinct user_id)              as people,
  count(distinct session_id)           as sessions,
  count(*)                             as events
from public.analytics_events
where user_id is not null
group by 1
order by 1 desc;

comment on view public.analytics_daily_active is
  'People and sessions per day. A person with no events on a day is simply absent.';

create or replace view public.analytics_event_volume as
select
  date_trunc('day', occurred_at)::date as day,
  name,
  count(*)                             as events,
  count(distinct user_id)              as people
from public.analytics_events
group by 1, 2
order by 1 desc, 3 desc;

comment on view public.analytics_event_volume is
  'Events per name per day. The "what is nobody using" query: order ascending.';

-- The onboarding funnel, which is the report most likely to change what gets
-- built next during a beta.
create or replace view public.analytics_onboarding_funnel as
with steps as (
  select
    session_id,
    max((name = 'onboarding_started')::int)   as started,
    max((name = 'onboarding_tour_done')::int) as toured,
    max((name = 'account_created')::int)      as created
  from public.analytics_events
  where name in ('onboarding_started', 'onboarding_tour_done', 'account_created')
  group by session_id
)
select
  count(*)                        as reached_welcome,
  sum(toured)                     as finished_tour,
  sum(created)                    as created_account,
  round(100.0 * sum(created) / nullif(count(*), 0), 1) as pct_completed
from steps
where started = 1;

-- Where in the six sign-up steps people stop.
create or replace view public.analytics_signup_dropoff as
select
  (props ->> 'step')::int as step,
  count(distinct session_id) filter (where name = 'onboarding_step_shown') as reached,
  count(distinct session_id) filter (where name = 'onboarding_abandoned')  as abandoned
from public.analytics_events
where name in ('onboarding_step_shown', 'onboarding_abandoned')
  and props ? 'step'
group by 1
order by 1;

-- Permission refusal, which decides whether Meadow works for a person at all.
create or replace view public.analytics_permission_outcomes as
select
  props ->> 'level'                                as level,
  count(*) filter (where props ->> 'granted' = 'true')  as granted,
  count(*) filter (where props ->> 'granted' = 'false') as refused
from public.analytics_events
where name = 'location_result'
group by 1;

-- =============================================================================
-- 6. Product metrics that need no events at all
-- =============================================================================
-- Derived from tables the product already writes. These answer "how many seeds
-- are people planting and collecting, and how often" without collecting one
-- extra byte about anybody. Prefer these to an event whenever both would work.

create or replace view public.metrics_daily_activity as
with planted as (
  select date_trunc('day', created_at)::date as day,
         count(*) as seeds_planted,
         count(distinct planter_id) as planters
  from public.seeds
  group by 1
),
collected as (
  select date_trunc('day', created_at)::date as day,
         count(*) as seeds_collected,
         count(distinct user_id) as collectors
  from public.collections
  group by 1
)
select
  coalesce(planted.day, collected.day) as day,
  coalesce(seeds_planted, 0)           as seeds_planted,
  coalesce(planters, 0)                as planters,
  coalesce(seeds_collected, 0)         as seeds_collected,
  coalesce(collectors, 0)              as collectors
from planted
full outer join collected on planted.day = collected.day
order by 1 desc;

comment on view public.metrics_daily_activity is
  'The core loop per day, straight from seeds and collections. No event tracking involved.';

-- How much of the weekly allowance people actually use. If most people never
-- reach 5, the limit is not the thing holding anybody back.
create or replace view public.metrics_weekly_allowance_use as
select
  date_trunc('week', created_at)::date as week,
  planter_id,
  count(*)                             as seeds_planted
from public.seeds
group by 1, 2;

comment on view public.metrics_weekly_allowance_use is
  'Seeds per person per week. Read the distribution before changing the free limit.';

-- Does a planted seed ever get found? The one number that says whether the
-- city is dense enough yet.
create or replace view public.metrics_seed_reach as
select
  date_trunc('week', s.created_at)::date as week,
  count(*)                                             as seeds,
  count(*) filter (where c.pickups > 0)                as found_at_least_once,
  round(avg(coalesce(c.pickups, 0))::numeric, 2)       as mean_pickups,
  max(coalesce(c.pickups, 0))                          as best
from public.seeds s
left join (
  select seed_id, count(*) as pickups
  from public.collections
  group by seed_id
) c on c.seed_id = s.id
group by 1
order by 1 desc;

comment on view public.metrics_seed_reach is
  'Share of seeds that anybody ever found. The health check for a new city.';

-- =============================================================================
-- 7. Retention
-- =============================================================================
-- Raw events are not kept for ever. Rollups are cheap; a per-person event log
-- that grows without end is a liability that gets worse every day it exists.
--
-- Call this from cron:
--   select public.meadow_purge_analytics(180);

create or replace function public.meadow_purge_analytics(keep_days int default 180)
returns bigint
language plpgsql
security definer
set search_path = public
as $$
declare
  removed bigint;
begin
  delete from public.analytics_events
  where occurred_at < now() - make_interval(days => keep_days);
  get diagnostics removed = row_count;
  return removed;
end $$;

comment on function public.meadow_purge_analytics(int) is
  'Deletes raw events older than keep_days. Run nightly. Rollup views survive only as far as the raw data does, so export anything you want to keep longer.';

-- =============================================================================
-- 8. Grants
-- =============================================================================
-- Set `meadow_grant_role` to the role PostgREST authenticates as, exactly as
-- in 001_notifications.sql.

do $$
declare
  meadow_grant_role text := 'meadow_app';
begin
  if not exists (select 1 from pg_roles where rolname = meadow_grant_role) then
    raise notice 'Role % does not exist; skipping grants. Set meadow_grant_role and re-run.', meadow_grant_role;
    return;
  end if;

  -- Insert only. The client can write events and can read the allow-list so a
  -- build can validate a name before sending. It can read nothing else.
  execute format('grant insert on public.analytics_events to %I', meadow_grant_role);
  execute format('grant select on public.analytics_event_names to %I', meadow_grant_role);
  execute format('grant usage, select on all sequences in schema public to %I', meadow_grant_role);
end $$;

commit;
