-- ============================================
-- supabase_onboarding_setup.sql
-- ============================================
-- Purpose: Repair Meadow onboarding/auth schema after the provider-neutral
-- migration and replace stale auth signup triggers that can cause:
--   Database error saving new user
--
-- Run this in the Supabase SQL Editor as a privileged role.

begin;

create extension if not exists pgcrypto;

create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  first_name text,
  last_name text,
  birthdate date,
  avatar_url text,
  onboarding_completed boolean not null default false,
  setup_completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.user_music_tastes (
  user_id uuid primary key references auth.users(id) on delete cascade,
  favorite_genres text[] not null default '{}'::text[],
  favorite_artists text[] not null default '{}'::text[],
  discovery_modes text[] not null default '{}'::text[],
  energy_level text,
  favorite_decade text,
  check (favorite_decade is null or favorite_decade = ANY(ARRAY['70s'::text, '80s'::text, '90s'::text, '2000s'::text, '2010s'::text, '2020s'::text])),
  check (energy_level is null or energy_level = ANY(ARRAY['low'::text, 'medium'::text, 'high'::text])),
  notes text,
  updated_at timestamptz not null default now()
);

create table if not exists public.public_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  handle text not null unique,
  display_name text not null,
  avatar_url text,
  banner_url text,
  status_text text,
  bio text,
  favorite_albums jsonb not null default '[]'::jsonb,
  provider_connections text[] not null default '{}'::text[],
  show_provider_connections boolean not null default true,
  joined_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.profile_follows (
  follower_user_id uuid not null references auth.users(id) on delete cascade,
  following_user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_user_id, following_user_id),
  constraint profile_follows_not_self check (follower_user_id <> following_user_id)
);

create or replace function public.set_current_timestamp_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists set_user_profiles_updated_at on public.user_profiles;
create trigger set_user_profiles_updated_at
before update on public.user_profiles
for each row
execute function public.set_current_timestamp_updated_at();

drop trigger if exists set_public_profiles_updated_at on public.public_profiles;
create trigger set_public_profiles_updated_at
before update on public.public_profiles
for each row
execute function public.set_current_timestamp_updated_at();

drop trigger if exists set_user_music_tastes_updated_at on public.user_music_tastes;
create trigger set_user_music_tastes_updated_at
before update on public.user_music_tastes
for each row
execute function public.set_current_timestamp_updated_at();

create or replace function public.normalize_Meadow_handle(raw_value text)
returns text
language sql
immutable
as $$
  select coalesce(
    nullif(
      left(
        trim(both '-' from regexp_replace(lower(coalesce(raw_value, '')), '[^a-z0-9]+', '-', 'g')),
        32
      ),
      ''
    ),
    'listener'
  );
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  inferred_display_name text;
  inferred_first_name text;
  inferred_last_name text;
  inferred_avatar_url text;
  inferred_birthdate date;
  inferred_handle text;
begin
  inferred_display_name := coalesce(
    nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
    nullif(trim(split_part(new.email, '@', 1)), ''),
    'Meadow Explorer'
  );

  inferred_first_name := nullif(trim(new.raw_user_meta_data ->> 'given_name'), '');
  inferred_last_name := nullif(trim(new.raw_user_meta_data ->> 'family_name'), '');
  inferred_avatar_url := nullif(trim(new.raw_user_meta_data ->> 'avatar_url'), '');

  begin
    if nullif(trim(new.raw_user_meta_data ->> 'birthdate'), '') is not null then
      inferred_birthdate := (new.raw_user_meta_data ->> 'birthdate')::date;
    end if;
  exception
    when others then
      inferred_birthdate := null;
  end;

  inferred_handle := public.normalize_Meadow_handle(inferred_display_name) || '-' || lower(left(replace(new.id::text, '-', ''), 6));

  insert into public.user_profiles (
    user_id,
    display_name,
    first_name,
    last_name,
    birthdate,
    avatar_url,
    onboarding_completed,
    setup_completed_at
  )
  values (
    new.id,
    inferred_display_name,
    inferred_first_name,
    inferred_last_name,
    inferred_birthdate,
    inferred_avatar_url,
    false,
    null
  )
  on conflict (user_id) do update
  set
    display_name = excluded.display_name,
    first_name = coalesce(public.user_profiles.first_name, excluded.first_name),
    last_name = coalesce(public.user_profiles.last_name, excluded.last_name),
    birthdate = coalesce(public.user_profiles.birthdate, excluded.birthdate),
    avatar_url = coalesce(public.user_profiles.avatar_url, excluded.avatar_url);

  insert into public.public_profiles (
    user_id,
    handle,
    display_name,
    avatar_url,
    provider_connections,
    show_provider_connections,
    joined_at
  )
  values (
    new.id,
    inferred_handle,
    inferred_display_name,
    inferred_avatar_url,
    case
      when coalesce(new.raw_app_meta_data -> 'providers', '[]'::jsonb) = '[]'::jsonb then array[]::text[]
      else array(
        select jsonb_array_elements_text(coalesce(new.raw_app_meta_data -> 'providers', '[]'::jsonb))
      )
    end,
    true,
    coalesce(new.created_at, now())
  )
  on conflict (user_id) do update
  set
    display_name = excluded.display_name,
    avatar_url = coalesce(public.public_profiles.avatar_url, excluded.avatar_url),
    provider_connections = case
      when cardinality(excluded.provider_connections) > 0 then excluded.provider_connections
      else public.public_profiles.provider_connections
    end;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
drop trigger if exists on_auth_user_created_profile on auth.users;
drop trigger if exists handle_new_user on auth.users;
drop trigger if exists create_user_profile_on_signup on auth.users;
drop trigger if exists create_profile_for_user on auth.users;

drop function if exists public.handle_new_auth_user_profile();

create trigger on_auth_user_created
after insert on auth.users
for each row
execute function public.handle_new_user();

insert into public.user_profiles (
  user_id,
  display_name,
  first_name,
  last_name,
  birthdate,
  avatar_url,
  onboarding_completed,
  setup_completed_at,
  created_at,
  updated_at
)
select
  au.id,
  coalesce(
    nullif(trim(au.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(au.raw_user_meta_data ->> 'name'), ''),
    nullif(trim(split_part(au.email, '@', 1)), ''),
    'Meadow Explorer'
  ),
  nullif(trim(au.raw_user_meta_data ->> 'given_name'), ''),
  nullif(trim(au.raw_user_meta_data ->> 'family_name'), ''),
  null,
  nullif(trim(au.raw_user_meta_data ->> 'avatar_url'), ''),
  false,
  null,
  coalesce(au.created_at, now()),
  now()
from auth.users au
on conflict (user_id) do nothing;

insert into public.public_profiles (
  user_id,
  handle,
  display_name,
  avatar_url,
  provider_connections,
  show_provider_connections,
  joined_at,
  created_at,
  updated_at
)
select
  au.id,
  public.normalize_Meadow_handle(
    coalesce(
      nullif(trim(au.raw_user_meta_data ->> 'full_name'), ''),
      nullif(trim(au.raw_user_meta_data ->> 'name'), ''),
      nullif(trim(split_part(au.email, '@', 1)), ''),
      'listener'
    )
  ) || '-' || lower(left(replace(au.id::text, '-', ''), 6)),
  coalesce(
    nullif(trim(au.raw_user_meta_data ->> 'full_name'), ''),
    nullif(trim(au.raw_user_meta_data ->> 'name'), ''),
    nullif(trim(split_part(au.email, '@', 1)), ''),
    'Meadow Explorer'
  ),
  nullif(trim(au.raw_user_meta_data ->> 'avatar_url'), ''),
  case
    when coalesce(au.raw_app_meta_data -> 'providers', '[]'::jsonb) = '[]'::jsonb then array[]::text[]
    else array(
      select jsonb_array_elements_text(coalesce(au.raw_app_meta_data -> 'providers', '[]'::jsonb))
    )
  end,
  true,
  coalesce(au.created_at, now()),
  coalesce(au.created_at, now()),
  now()
from auth.users au
on conflict (user_id) do nothing;

commit;
