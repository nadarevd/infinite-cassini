-- Meadow — unlimited planting, and Meadow+ free for the testers
-- =============================================================================
-- Destination: sheepjet/services/meadow/sql/026_unlimited_planting_and_tester_pro.sql
-- (drafted in the app repo; copy it across, it has not been applied anywhere).
--
-- 1. Planting is unlimited for everybody, for now. `meadow_planting_unlimited()`
--    is the one switch: while it answers true, `plant_seed` never raises MW004
--    and `planting_allowance()` answers `weekly_limit = null`, which the app
--    reads as "no limit" (PlantingAllowance.isUnlimited) and so stops showing
--    a weekly counter. The limit machinery from 021 (meadow_weekly_drop_limit,
--    meadow_planting_overrides, meadow_drop_limit_for) is untouched, so turning
--    the limit back on is one `create or replace` of the switch to `false`.
--
-- 2. Meadow+ (`profiles.is_premium`, 001; not client-writable since 009) is
--    granted to every account that exists when this runs, and to every
--    account created before the grant window closes. Each grant is recorded in
--    `meadow_tester_grants` with a `review_by` date, so the grandfathering can
--    be found and reviewed later rather than living as an anonymous `true` in
--    profiles. Nothing expires automatically: on or after `review_by`, decide
--    and run the queries in the notes at the bottom.
--
--    What is_premium buys server side today: 30-day seeds instead of 7
--    (meadow_seed_lifetime, 009), the planter's marker skin on the map (003),
--    and no weekly limit (moot while section 1 is on). The app ignores
--    is_premium while BetaMode.plusEnabled is false and shows no paywall.
--
-- Note: 021_curators_checks.sql expects MW004 at ten seeds, so on a test
-- database it must run before this file is applied.
--
-- Idempotent and transactional.
-- =============================================================================

begin;

do $$
begin
  if to_regprocedure('public.meadow_drop_limit_for(uuid)') is null
     or to_regprocedure('public.planting_allowance()') is null then
    raise exception 'Apply 021_curators_and_nearest_seed.sql first: this replaces its plant_seed and planting_allowance.';
  end if;
end $$;

-- -----------------------------------------------------------------------------
-- 1. Unlimited planting
-- -----------------------------------------------------------------------------
-- The switch. `false` restores 021's weekly limit exactly.
create or replace function public.meadow_planting_unlimited()
returns boolean language sql immutable as $$ select true $$;

-- 021's allowance; `weekly_limit` is null while planting is unlimited.
create or replace function public.planting_allowance()
returns table (used integer, weekly_limit integer)
language sql stable
security definer set search_path = public, pg_temp as $$
  select public.plants_this_week(),
         case when public.meadow_planting_unlimited() then null
              else public.meadow_drop_limit_for(public.current_user_id()) end
   where public.current_user_id() is not null;
$$;
revoke execute on function public.planting_allowance() from public, anon;
grant execute on function public.planting_allowance() to authenticated;

-- 021's body; the only change is `not meadow_planting_unlimited()` in the check.
create or replace function public.plant_seed(
  provider text,
  provider_track_id text,
  track_name text,
  artist_name text,
  lat double precision,
  lon double precision,
  album_name text default null,
  album_art_url text default null,
  preview_url text default null,
  genre text default null,
  message text default null,
  place_ids text[] default '{}',
  place_name text default null
)
returns public.seeds
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
#variable_conflict use_variable
declare
  v_me uuid := public.current_user_id();
  v_premium boolean;
  v_note text := nullif(btrim(message), '');
  v_row public.seeds;
begin
  if v_me is null then
    raise exception 'Sign in to plant seeds.' using errcode = '42501';
  end if;

  if lat is null or lon is null or lat not between -90 and 90 or lon not between -180 and 180 then
    raise exception 'That location is not on Earth.' using errcode = '22023';
  end if;

  select p.is_premium into v_premium from public.profiles p where p.id = v_me;

  -- Serialise this person's plantings, so two taps at once cannot both read
  -- "9 this week" and both plant the tenth.
  perform pg_advisory_xact_lock(hashtextextended(v_me::text, 0));

  if not public.meadow_planting_unlimited()
     and not coalesce(v_premium, false)
     and public.plants_this_week() >= public.meadow_drop_limit_for(v_me) then
    raise exception 'That is all your seeds for this week.' using errcode = 'MW004';
  end if;

  insert into public.seeds (user_id, provider, provider_track_id, track_name, artist_name,
                            album_name, album_art_url, preview_url, genre, message,
                            location, place_ids, place_name, created_at, expires_at)
  values (v_me, provider, provider_track_id, track_name, artist_name,
          album_name, album_art_url, preview_url, genre, v_note,
          st_setsrid(st_makepoint(lon, lat), 4326)::geography,
          coalesce(place_ids, '{}'), place_name,
          now(), now() + public.meadow_seed_lifetime(coalesce(v_premium, false)))
  returning * into v_row;

  return v_row;
end;
$$;

comment on function public.plant_seed(text, text, text, text, double precision, double precision,
                                      text, text, text, text, text, text[], text) is
  'Plants a seed for the caller. Enforces the weekly limit (meadow_drop_limit_for) unless meadow_planting_unlimited(), sets lifetime and creation time. Raises MW004 when out of seeds.';

-- -----------------------------------------------------------------------------
-- 2. Meadow+ for the testers
-- -----------------------------------------------------------------------------
-- One row per grandfathered account. Owner only, like 021's overrides: no API
-- role can read or write it.
create table if not exists public.meadow_tester_grants (
  user_id    uuid primary key references public.profiles(id) on delete cascade,
  granted_at timestamptz not null default now(),
  review_by  date not null,
  note       text not null default 'Tester grandfathered into Meadow+ (026).'
);
alter table public.meadow_tester_grants enable row level security;
revoke all on public.meadow_tester_grants from public, anon, authenticated, meadow_auth;

-- Accounts created before this date are grandfathered, and every grant is
-- due for review on it. Move it with `create or replace`.
create or replace function public.meadow_tester_grant_window_end()
returns date language sql immutable as $$ select date '2026-11-04' $$;
revoke execute on function public.meadow_tester_grant_window_end() from public, anon, authenticated;

-- Everyone here now. Only accounts that were not already premium, so ending
-- the grant can never take Meadow+ from somebody who paid for it.
insert into public.meadow_tester_grants (user_id, review_by)
select p.id, public.meadow_tester_grant_window_end()
  from public.profiles p
 where not p.is_premium
on conflict (user_id) do nothing;

update public.profiles p
   set is_premium = true
  from public.meadow_tester_grants g
 where g.user_id = p.id
   and not p.is_premium;

-- And everyone who signs up before the window closes.
create or replace function public.meadow_grant_tester_pro() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if current_date < public.meadow_tester_grant_window_end() and not new.is_premium then
    insert into public.meadow_tester_grants (user_id, review_by)
    values (new.id, public.meadow_tester_grant_window_end())
    on conflict (user_id) do nothing;
    update public.profiles set is_premium = true where id = new.id;
  end if;
  return null;
end;
$$;
revoke execute on function public.meadow_grant_tester_pro() from public, anon, authenticated;

drop trigger if exists trg_grant_tester_pro on public.profiles;
create trigger trg_grant_tester_pro
  after insert on public.profiles
  for each row execute function public.meadow_grant_tester_pro();

commit;

-- Review (owner, on or after review_by): who is grandfathered.
--   select g.*, p.handle from public.meadow_tester_grants g join public.profiles p on p.id = g.user_id;
--
-- Ending the grant without touching paying subscribers:
-- begin;
--   drop trigger if exists trg_grant_tester_pro on public.profiles;
--   update public.profiles p set is_premium = false
--     from public.meadow_tester_grants g where g.user_id = p.id;
--   delete from public.meadow_tester_grants;
-- commit;
--
-- Turning the weekly limit back on (the app shows its counter again on its
-- next allowance refresh):
--   create or replace function public.meadow_planting_unlimited()
--     returns boolean language sql immutable as $$ select false $$;
--
-- Rollback:
-- begin;
--   drop trigger if exists trg_grant_tester_pro on public.profiles;
--   drop function if exists public.meadow_grant_tester_pro();
--   update public.profiles p set is_premium = false
--     from public.meadow_tester_grants g where g.user_id = p.id;
--   drop table if exists public.meadow_tester_grants;
--   drop function if exists public.meadow_tester_grant_window_end();
--   -- planting_allowance and plant_seed: re-run section 1 of 021_curators_and_nearest_seed.sql.
--   drop function if exists public.meadow_planting_unlimited();
-- commit;
