-- Meadow — seed distance tiers
-- =============================================================================
-- Two RPCs that put the distance rules on the server, where the client cannot
-- talk its way past them. Idempotent and transactional: safe to run more than
-- once, and it applies whole or not at all.
--
--   psql "$MEADOW_DATABASE_URL" -v ON_ERROR_STOP=1 -f 005_seed_distance.sql
--
-- -----------------------------------------------------------------------------
-- THE THREE RADII
-- -----------------------------------------------------------------------------
--
--   150 m  discovery  the seed is on your map, as a mystery
--    80 m  reveal     you can see (and hear) what was planted
--    50 m  collect    you can pick it up
--
-- These mirror `GameRules` in Models/Seed.swift. Change one, change both.
--
-- 1. **`nearby_seeds(lat, lon, radius)`** wraps `nearby_seeds_v2` and nulls
--    the track and message columns of every seed further than 80 m, unless it
--    is yours or you already collected it. Hiding the song only on the map is
--    not hiding it: anybody with a proxy could read it out of the response.
--    The caller is read from the JWT, not passed in, so it cannot ask on
--    somebody else's behalf.
--
-- 2. **`collect_seed(seed_id, lat, lon)`** replaces the plain insert into
--    `collections`, which checked nothing — not distance, not expiry, not
--    ownership. Refusals are raised with their own SQLSTATEs so the client
--    can map them onto verdicts it already has copy for:
--
--      MW001  too far (more than 50 m from the reported position)
--      MW002  expired
--      MW003  your own seed
--      P0002  no such seed
--
--    It returns 'collected', or 'already_collected' for a repeat.
--
-- The position is still the phone's word. This makes cheating a deliberate
-- act (spoofing GPS) rather than an accident of the API, which is the honest
-- ceiling for a location game without attestation.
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
  required text[] := array['seeds', 'collections'];
  t text;
begin
  foreach t in array required loop
    if to_regclass('public.' || t) is null then
      missing := missing || t;
    end if;
  end loop;

  if array_length(missing, 1) > 0 then
    raise exception
      'Cannot apply seed distance: missing table(s): %. This migration expects the schema the iOS client already reads.',
      array_to_string(missing, ', ');
  end if;

  if not exists (select 1 from pg_extension where extname = 'postgis') then
    raise exception 'Cannot apply seed distance: PostGIS is not installed in this database.';
  end if;

  if not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                 where n.nspname = 'public' and p.proname = 'nearby_seeds_v2') then
    raise exception 'Cannot apply seed distance: nearby_seeds_v2 is missing. nearby_seeds wraps it.';
  end if;

  if to_regprocedure('public.meadow_current_user_id()') is null then
    raise exception
      'Cannot apply seed distance: meadow_current_user_id() is missing. Apply 001_notifications.sql first.';
  end if;
end $$;

-- =============================================================================
-- 1. The radii, in one place
-- =============================================================================

create or replace function public.meadow_reveal_radius()
returns double precision language sql immutable as $$ select 80::double precision $$;

create or replace function public.meadow_collect_radius()
returns double precision language sql immutable as $$ select 50::double precision $$;

comment on function public.meadow_reveal_radius() is
  'Metres within which a seed shows its song. Mirrors GameRules.revealRadius.';
comment on function public.meadow_collect_radius() is
  'Metres within which a seed can be collected. Mirrors GameRules.collectRadius.';

-- =============================================================================
-- 2. nearby_seeds — the song stays on the server until you are close
-- =============================================================================
-- Returns jsonb rows rather than a declared table so it keeps whatever shape
-- `nearby_seeds_v2` has, column for column; the only change is which values
-- are null. Distance is measured here from the seed's own `location`, not
-- trusted from anything v2 returns.

create or replace function public.nearby_seeds(lat double precision, lon double precision, radius double precision)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_variable
declare
  v_me uuid := public.meadow_current_user_id();
  v_here geography := st_setsrid(st_makepoint(lon, lat), 4326)::geography;
begin
  if v_me is null then
    return;   -- anonymous: nothing, rather than an error
  end if;

  return query
  select case
           when n.user_id = v_me
             or coalesce(n.collected_by_me, false)
             or st_distance(s.location::geography, v_here) <= public.meadow_reveal_radius()
           then to_jsonb(n)
           else to_jsonb(n) || jsonb_build_object(
             'provider',          null,
             'provider_track_id', null,
             'track_name',        null,
             'artist_name',       null,
             'album_name',        null,
             'album_art_url',     null,
             'preview_url',       null,
             'genre',             null,
             'message',           null)
         end
  from public.nearby_seeds_v2(in_lat => lat, in_lng => lon,
                              in_radius_meters => least(radius, 150), in_user_id => v_me) n
  join public.seeds s on s.id = n.id;
end;
$$;

comment on function public.nearby_seeds(double precision, double precision, double precision) is
  'Seeds around the caller, with track and message nulled beyond meadow_reveal_radius() unless owned or collected.';

-- =============================================================================
-- 3. collect_seed — the checks the plain insert never made
-- =============================================================================

create or replace function public.collect_seed(seed_id uuid, lat double precision, lon double precision)
returns text
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_variable
declare
  v_me uuid := public.meadow_current_user_id();
  v_seed public.seeds%rowtype;
  v_rows int;
begin
  if v_me is null then
    raise exception 'Sign in to collect seeds.' using errcode = '42501';
  end if;

  select * into v_seed from public.seeds s where s.id = collect_seed.seed_id;
  if not found then
    raise exception 'That seed no longer exists.' using errcode = 'P0002';
  end if;

  -- The same order as Seed.reach on the client: what walking cannot fix first.
  if exists (select 1 from public.collections c
             where c.user_id = v_me and c.seed_id = v_seed.id) then
    return 'already_collected';
  end if;

  if v_seed.user_id = v_me then
    raise exception 'You planted this seed.' using errcode = 'MW003';
  end if;

  if v_seed.expires_at <= now() then
    raise exception 'That seed has expired.' using errcode = 'MW002';
  end if;

  if st_distance(v_seed.location::geography,
                 st_setsrid(st_makepoint(lon, lat), 4326)::geography) > public.meadow_collect_radius() then
    raise exception 'Too far away to collect.' using errcode = 'MW001';
  end if;

  insert into public.collections (user_id, seed_id)
  values (v_me, v_seed.id)
  on conflict do nothing;
  get diagnostics v_rows = row_count;

  return case when v_rows = 0 then 'already_collected' else 'collected' end;
end;
$$;

comment on function public.collect_seed(uuid, double precision, double precision) is
  'Collects a seed for the caller if within meadow_collect_radius() and unexpired. Raises MW001/MW002/MW003.';

-- =============================================================================
-- 4. Grants
-- =============================================================================
-- Set `meadow_grant_role` to the role PostgREST authenticates as.
--
-- Once every client in use is on the build that calls `collect_seed`, revoke
-- the direct insert so the checks cannot be walked around:
--
--   revoke insert on public.collections from authenticated;
--
-- It is not done here because older builds still insert directly, and a
-- migration that breaks collecting for them is worse than one more release of
-- the old gap.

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

  execute format('grant execute on function public.nearby_seeds(double precision, double precision, double precision) to %I', meadow_grant_role);
  execute format('grant execute on function public.collect_seed(uuid, double precision, double precision) to %I', meadow_grant_role);
end $$;

commit;

-- =============================================================================
-- Rollback
-- =============================================================================
-- begin;
--   drop function if exists public.collect_seed(uuid, double precision, double precision);
--   drop function if exists public.nearby_seeds(double precision, double precision, double precision);
--   drop function if exists public.meadow_collect_radius();
--   drop function if exists public.meadow_reveal_radius();
-- commit;
