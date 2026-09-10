-- Meadow — in-app notifications
-- =============================================================================
-- Creates the event table, the collapsed read view, the triggers that file
-- events, and the two RPCs the app calls. Idempotent and transactional: safe
-- to run more than once, and it applies whole or not at all.
--
--   psql "$MEADOW_DATABASE_URL" -v ON_ERROR_STOP=1 -f 001_notifications.sql
--
-- -----------------------------------------------------------------------------
-- TWO THINGS TO CHECK BEFORE RUNNING
-- -----------------------------------------------------------------------------
--
-- 1. `meadow_current_user_id()` below decides who the caller is, from the JWT.
--    It assumes the Better Auth token puts the profile id in `sub`. Your
--    existing views already resolve the viewer somehow — `activity_feed`
--    computes `actor_followed_by_me` and `collected_by_me` from it. Make this
--    function match whatever they do. Everything else in this file goes
--    through it, so this is the only line to get right.
--
-- 2. `meadow_grant_role` at the bottom names the role PostgREST authenticates
--    as. Set it to yours.
--
-- Both are isolated on purpose: nothing else in this migration hardcodes an
-- assumption about your auth setup.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Preflight. Fail loudly and early rather than leaving half a feature behind.
-- -----------------------------------------------------------------------------
do $$
declare
  missing text[] := '{}';
  required text[] := array[
    'profiles', 'activity', 'activity_comments', 'activity_likes',
    'activity_reposts', 'follows', 'collections', 'seeds', 'user_blocks'
  ];
  t text;
begin
  foreach t in array required loop
    if to_regclass('public.' || t) is null then
      missing := missing || t;
    end if;
  end loop;

  if array_length(missing, 1) > 0 then
    raise exception
      'Cannot apply notifications: missing table(s): %. This migration expects the schema the iOS client already reads.',
      array_to_string(missing, ', ');
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- Who is asking.
-- -----------------------------------------------------------------------------
create or replace function public.meadow_current_user_id()
returns uuid
language plpgsql
stable
set search_path = public, pg_temp
as $$
declare
  v_raw text := nullif(current_setting('request.jwt.claims', true), '');
begin
  if v_raw is null then
    return null;                      -- no token: an anonymous request
  end if;
  return nullif(v_raw::jsonb ->> 'sub', '')::uuid;
exception
  -- An absent, empty or malformed token means "nobody", not "server error".
  -- Casting the claims directly is the obvious spelling and it is wrong:
  -- PostgREST sets this GUC to the empty string for an unauthenticated
  -- request, `''::jsonb` raises, and every read of the view 500s instead of
  -- returning an empty list.
  when invalid_text_representation then
    return null;
end;
$$;

comment on function public.meadow_current_user_id() is
  'The caller''s profile id, from the PostgREST JWT. Single point of truth for identity in the notification code — align it with the rest of the schema.';

-- -----------------------------------------------------------------------------
-- Events
--
-- One row per *thing that happened*. The app never sees these; it reads the
-- collapsed view below. Storing events rather than collapsed rows is what lets
-- a count be exact — "5 others" is a `count(distinct actor_id)`, not a number
-- somebody incremented and hoped stayed right.
-- -----------------------------------------------------------------------------
create table if not exists public.notification_events (
  id            uuid primary key default gen_random_uuid(),

  -- Who is being told.
  user_id       uuid not null references public.profiles(id) on delete cascade,

  -- What happened. Matches MeadowNotification.Kind.key on the client:
  -- liked | commented | reposted | followed | pickedUp | trending
  -- | grew.sprout | grew.bloom | grew.tree
  kind          text not null,

  -- What it happened to. post | seed | you
  subject_kind  text not null,
  -- Null only when subject_kind = 'you'.
  subject_id    uuid,

  -- Who did it. Null for milestones, which nobody performed.
  actor_id      uuid references public.profiles(id) on delete cascade,

  created_at    timestamptz not null default now(),
  -- Per event, not per collapsed row: a row is read only once every event in
  -- it is, so a new like correctly makes an already-read row unread again.
  read_at       timestamptz,

  constraint notification_events_subject_shape check (
    (subject_kind = 'you' and subject_id is null)
    or (subject_kind in ('post', 'seed') and subject_id is not null)
  ),
  constraint notification_events_no_self_notify check (user_id is distinct from actor_id)
);

-- One event per (recipient, kind, subject, actor). Liking, unliking and
-- liking again is one notification, not three — `coalesce` rather than
-- `nulls not distinct` so this works below PostgreSQL 15, where several NULLs
-- would each be treated as distinct and the constraint would not bite.
create unique index if not exists notification_events_dedup
  on public.notification_events (
    user_id, kind, subject_kind,
    coalesce(subject_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(actor_id,   '00000000-0000-0000-0000-000000000000'::uuid)
  );

-- The view groups by exactly this.
create index if not exists notification_events_group
  on public.notification_events (user_id, kind, subject_kind, subject_id, created_at desc);

-- The badge, which is read far more often than the list.
create index if not exists notification_events_unread
  on public.notification_events (user_id)
  where read_at is null;

-- Row-level security. The view below also filters by caller, deliberately:
-- a view runs with its owner's rights on PostgreSQL 14 and earlier, so RLS on
-- the table alone would not protect it. Two independent locks, either
-- sufficient.
alter table public.notification_events enable row level security;

drop policy if exists notification_events_own on public.notification_events;
create policy notification_events_own
  on public.notification_events
  for select
  using (user_id = public.meadow_current_user_id());

-- No insert, update or delete policy, and that is the design: events are born
-- in triggers and marked read through the RPCs, both of which run as the
-- owner. A client that could write here could fabricate notifications.

-- -----------------------------------------------------------------------------
-- Suppression
-- -----------------------------------------------------------------------------
create or replace function public.meadow_notifications_suppressed(
  p_recipient uuid,
  p_actor uuid
)
returns boolean
language sql
stable
set search_path = public, pg_temp
as $$
  select
    p_recipient is null
    or p_recipient = p_actor          -- never tell someone about themselves
    or exists (
      select 1 from public.user_blocks b
       where (b.blocker_id = p_recipient and b.blocked_id = p_actor)
          or (b.blocker_id = p_actor and b.blocked_id = p_recipient)
    );
$$;

comment on function public.meadow_notifications_suppressed(uuid, uuid) is
  'Blocks in either direction stop the notification. Mutes deliberately do not: a mute hides a feed, it is not a request to stop being told who followed you.';

-- -----------------------------------------------------------------------------
-- Filing an event
-- -----------------------------------------------------------------------------
create or replace function public.meadow_file_notification(
  p_recipient uuid,
  p_kind text,
  p_subject_kind text,
  p_subject_id uuid,
  p_actor uuid
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if public.meadow_notifications_suppressed(p_recipient, p_actor) then
    return;
  end if;

  insert into public.notification_events (user_id, kind, subject_kind, subject_id, actor_id)
  values (p_recipient, p_kind, p_subject_kind, p_subject_id, p_actor)
  -- Keeping the original timestamp is the anti-spam rule: someone toggling a
  -- like cannot repeatedly bump their way back to the top of your inbox.
  on conflict do nothing;
end;
$$;

-- -----------------------------------------------------------------------------
-- Triggers: likes, comments, reposts on an activity
--
-- All three notify the activity's author and are identical but for the kind,
-- so they share one function and read it from TG_ARGV.
-- -----------------------------------------------------------------------------
create or replace function public.meadow_on_activity_reaction()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_author uuid;
begin
  select a.actor_id into v_author
    from public.activity a
   where a.id = new.activity_id;

  perform public.meadow_file_notification(
    v_author, TG_ARGV[0], 'post', new.activity_id, new.user_id);
  return new;
end;
$$;

drop trigger if exists notify_on_like on public.activity_likes;
create trigger notify_on_like
  after insert on public.activity_likes
  for each row execute function public.meadow_on_activity_reaction('liked');

drop trigger if exists notify_on_comment on public.activity_comments;
create trigger notify_on_comment
  after insert on public.activity_comments
  for each row execute function public.meadow_on_activity_reaction('commented');

drop trigger if exists notify_on_repost on public.activity_reposts;
create trigger notify_on_repost
  after insert on public.activity_reposts
  for each row execute function public.meadow_on_activity_reaction('reposted');

-- -----------------------------------------------------------------------------
-- Trigger: follows
-- -----------------------------------------------------------------------------
create or replace function public.meadow_on_follow()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  perform public.meadow_file_notification(
    new.followee_id, 'followed', 'you', null, new.follower_id);
  return new;
end;
$$;

drop trigger if exists notify_on_follow on public.follows;
create trigger notify_on_follow
  after insert on public.follows
  for each row execute function public.meadow_on_follow();

-- -----------------------------------------------------------------------------
-- Trigger: pickups, growth, and traction
--
-- One insert into `collections` can produce up to three notifications, and the
-- two milestones are counted from `collections` itself rather than read from
-- `seeds.pick_ups`. That column is maintained elsewhere, and a milestone that
-- depends on somebody else's bookkeeping being current is a milestone that
-- fires twice or never.
-- -----------------------------------------------------------------------------
create or replace function public.meadow_growth_stage(p_pickups bigint)
returns text
language sql
immutable
as $$
  -- Mirrors Seed.growthStage on the client. If one moves, move both.
  select case when p_pickups < 3 then 'sprout'
              when p_pickups < 10 then 'bloom'
              else 'tree' end;
$$;

create or replace function public.meadow_on_collection()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_planter   uuid;
  v_after     bigint;
  v_recent    bigint;
  v_stage     text;
  v_prior     text;
begin
  select s.user_id into v_planter from public.seeds s where s.id = new.seed_id;
  if v_planter is null then
    return new;
  end if;

  perform public.meadow_file_notification(
    v_planter, 'pickedUp', 'seed', new.seed_id, new.user_id);

  select count(*) into v_after
    from public.collections c where c.seed_id = new.seed_id;

  v_stage := public.meadow_growth_stage(v_after);
  v_prior := public.meadow_growth_stage(v_after - 1);

  -- Only on the crossing. Filing it on every later pickup would be a lie
  -- told daily; the dedup index would swallow it, but the intent matters.
  if v_stage is distinct from v_prior then
    perform public.meadow_file_notification(
      v_planter, 'grew.' || v_stage, 'seed', new.seed_id, null);
  end if;

  -- Traction is a *rate*, which is the whole difference between "this is
  -- happening" and "this has happened". Five pickups inside a day; the dedup
  -- index makes it fire once per seed regardless.
  select count(*) into v_recent
    from public.collections c
   where c.seed_id = new.seed_id
     and c.created_at > now() - interval '24 hours';

  if v_recent >= 5 then
    perform public.meadow_file_notification(
      v_planter, 'trending', 'seed', new.seed_id, null);
  end if;

  return new;
end;
$$;

drop trigger if exists notify_on_collection on public.collections;
create trigger notify_on_collection
  after insert on public.collections
  for each row execute function public.meadow_on_collection();

-- -----------------------------------------------------------------------------
-- The collapsed view — what the app reads
--
-- One row per (kind, subject). `actors` is the three most recent distinct
-- people as JSON, so a row draws without a second request. The lateral join
-- runs per group rather than per event, which is what keeps this from
-- degrading on a post that takes off.
-- -----------------------------------------------------------------------------
create or replace view public.notifications as
with grouped as (
  select
    e.user_id,
    e.kind,
    e.subject_kind,
    e.subject_id,
    max(e.created_at)                as last_event_at,
    count(distinct e.actor_id)       as actor_count,
    bool_and(e.read_at is not null)  as is_read
  from public.notification_events e
  -- Filtered here as well as by RLS: on PostgreSQL 14 and earlier a view runs
  -- with its owner's rights and would otherwise see every row in the table.
  where e.user_id = public.meadow_current_user_id()
  group by e.user_id, e.kind, e.subject_kind, e.subject_id
)
select
  g.user_id,
  g.kind,
  g.subject_kind,
  g.subject_id,
  g.last_event_at,
  g.actor_count::int as actor_count,
  g.is_read,
  coalesce(a.actors, '[]'::json) as actors,
  case g.subject_kind
    when 'seed' then (select s.track_name from public.seeds s where s.id = g.subject_id)
    when 'post' then (select left(coalesce(p.body, ''), 140) from public.activity p where p.id = g.subject_id)
    else null
  end as subject_title
from grouped g
left join lateral (
  select json_agg(
           json_build_object(
             'id',           pr.id,
             'display_name', pr.display_name,
             'handle',       pr.handle,
             'avatar_url',   pr.avatar_url
           )
           order by recent.last_at desc
         ) as actors
    from (
      select e.actor_id, max(e.created_at) as last_at
        from public.notification_events e
       where e.user_id      = g.user_id
         and e.kind         = g.kind
         and e.subject_kind = g.subject_kind
         and e.subject_id is not distinct from g.subject_id
         and e.actor_id is not null
       group by e.actor_id
       -- `actor_id` only to break ties deterministically: a trigger can file
       -- several events in one transaction, and they all carry the same
       -- transaction timestamp, so without this the three faces shown could
       -- differ between two reads of an unchanged row.
       order by max(e.created_at) desc, e.actor_id
       limit 3
    ) recent
    join public.profiles pr on pr.id = recent.actor_id
) a on true;

comment on view public.notifications is
  'One row per (recipient, kind, subject). Read by GET /notifications?user_id=eq.<me>&order=last_event_at.desc.';

-- -----------------------------------------------------------------------------
-- Marking read
--
-- Neither RPC takes a user id. The caller is read from the JWT, because a
-- user id in the payload is a user id the client can change — and marking
-- somebody else's inbox read is a small but real thing to be able to do.
-- -----------------------------------------------------------------------------
create or replace function public.mark_notifications_read(in_rows jsonb)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := public.meadow_current_user_id();
begin
  if v_me is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  update public.notification_events e
     set read_at = now()
    from jsonb_to_recordset(coalesce(in_rows, '[]'::jsonb))
           as r(kind text, subject_kind text, subject_id uuid)
   where e.user_id      = v_me
     and e.read_at is null
     and e.kind         = r.kind
     and e.subject_kind = r.subject_kind
     and e.subject_id is not distinct from r.subject_id;
end;
$$;

create or replace function public.mark_all_notifications_read()
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_me uuid := public.meadow_current_user_id();
begin
  if v_me is null then
    raise exception 'Not authenticated' using errcode = '28000';
  end if;

  update public.notification_events
     set read_at = now()
   where user_id = v_me
     and read_at is null;
end;
$$;

-- -----------------------------------------------------------------------------
-- Grants
--
-- Set `meadow_grant_role` to the role PostgREST authenticates as. Nothing is
-- granted on `notification_events` itself: the app reads the view and writes
-- through the two RPCs, and nothing else should reach the table.
-- -----------------------------------------------------------------------------
do $$
declare
  meadow_grant_role text := 'authenticated';   -- <<< set me
begin
  if not exists (select 1 from pg_roles where rolname = meadow_grant_role) then
    raise warning
      'Role % does not exist — grants skipped. Re-run this block with your PostgREST role or the app will get 401/404s.',
      meadow_grant_role;
    return;
  end if;

  execute format('grant select on public.notifications to %I', meadow_grant_role);
  execute format('grant execute on function public.mark_notifications_read(jsonb) to %I', meadow_grant_role);
  execute format('grant execute on function public.mark_all_notifications_read() to %I', meadow_grant_role);
  execute format('grant execute on function public.meadow_current_user_id() to %I', meadow_grant_role);
end $$;

commit;

-- =============================================================================
-- Rollback
-- =============================================================================
-- begin;
--   drop trigger if exists notify_on_like       on public.activity_likes;
--   drop trigger if exists notify_on_comment    on public.activity_comments;
--   drop trigger if exists notify_on_repost     on public.activity_reposts;
--   drop trigger if exists notify_on_follow     on public.follows;
--   drop trigger if exists notify_on_collection on public.collections;
--   drop view if exists public.notifications;
--   drop function if exists public.mark_notifications_read(jsonb);
--   drop function if exists public.mark_all_notifications_read();
--   drop function if exists public.meadow_on_activity_reaction();
--   drop function if exists public.meadow_on_follow();
--   drop function if exists public.meadow_on_collection();
--   drop function if exists public.meadow_growth_stage(bigint);
--   drop function if exists public.meadow_file_notification(uuid, text, text, uuid, uuid);
--   drop function if exists public.meadow_notifications_suppressed(uuid, uuid);
--   drop table if exists public.notification_events;
--   drop function if exists public.meadow_current_user_id();
-- commit;
