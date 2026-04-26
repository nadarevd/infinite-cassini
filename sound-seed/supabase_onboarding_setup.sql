-- ============================================
-- SoundSeed Onboarding Schema
-- ============================================
-- Run this in the Supabase SQL editor before testing the new
-- auth + setup flow.
--
-- onboarding_completed is the one-time setup toggle:
-- false = user is still new and must finish setup
-- true  = user skips setup on future logins
-- ============================================

begin;

create or replace function public.set_row_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = timezone('utc', now());
  return new;
end;
$$;

create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null,
  first_name text,
  last_name text,
  birthdate date,
  avatar_url text,
  spotify_connected boolean not null default false,
  onboarding_completed boolean not null default false,
  setup_completed_at timestamptz,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint user_profiles_display_name_check check (char_length(trim(display_name)) >= 2),
  constraint user_profiles_setup_completion_check check (
    onboarding_completed = false or setup_completed_at is not null
  )
);

create table if not exists public.user_music_tastes (
  user_id uuid primary key references public.user_profiles (user_id) on delete cascade,
  favorite_genres text[] not null default '{}',
  favorite_artists text[] not null default '{}',
  discovery_modes text[] not null default '{}',
  energy_level text,
  favorite_decade text,
  notes text,
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint user_music_tastes_energy_check check (
    energy_level is null or energy_level in ('low', 'medium', 'high')
  ),
  constraint user_music_tastes_decade_check check (
    favorite_decade is null or favorite_decade in ('70s', '80s', '90s', '2000s', '2010s', '2020s')
  )
);

drop trigger if exists user_profiles_set_updated_at on public.user_profiles;
create trigger user_profiles_set_updated_at
before update on public.user_profiles
for each row
execute function public.set_row_updated_at();

drop trigger if exists user_music_tastes_set_updated_at on public.user_music_tastes;
create trigger user_music_tastes_set_updated_at
before update on public.user_music_tastes
for each row
execute function public.set_row_updated_at();

create or replace function public.handle_new_auth_user_profile()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.user_profiles (
    user_id,
    display_name,
    first_name,
    last_name,
    birthdate,
    avatar_url,
    spotify_connected
  )
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'SoundSeed Explorer'
    ),
    nullif(trim(new.raw_user_meta_data ->> 'first_name'), ''),
    nullif(trim(new.raw_user_meta_data ->> 'last_name'), ''),
    nullif(new.raw_user_meta_data ->> 'birthdate', '')::date,
    nullif(trim(new.raw_user_meta_data ->> 'avatar_url'), ''),
    coalesce(new.raw_app_meta_data -> 'providers', '[]'::jsonb) ? 'spotify'
  )
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile
after insert on auth.users
for each row
execute function public.handle_new_auth_user_profile();

insert into public.user_profiles (
  user_id,
  display_name,
  first_name,
  last_name,
  birthdate,
  avatar_url,
  spotify_connected,
  onboarding_completed,
  setup_completed_at
)
select
  users.id,
  coalesce(
    nullif(trim(users.raw_user_meta_data ->> 'full_name'), ''),
    nullif(split_part(coalesce(users.email, ''), '@', 1), ''),
    'SoundSeed Explorer'
  ),
  nullif(trim(users.raw_user_meta_data ->> 'first_name'), ''),
  nullif(trim(users.raw_user_meta_data ->> 'last_name'), ''),
  nullif(users.raw_user_meta_data ->> 'birthdate', '')::date,
  nullif(trim(users.raw_user_meta_data ->> 'avatar_url'), ''),
  coalesce(users.raw_app_meta_data -> 'providers', '[]'::jsonb) ? 'spotify',
  false,
  null
from auth.users as users
on conflict (user_id) do update
set
  display_name = excluded.display_name,
  first_name = coalesce(excluded.first_name, public.user_profiles.first_name),
  last_name = coalesce(excluded.last_name, public.user_profiles.last_name),
  birthdate = coalesce(excluded.birthdate, public.user_profiles.birthdate),
  avatar_url = coalesce(excluded.avatar_url, public.user_profiles.avatar_url),
  spotify_connected = public.user_profiles.spotify_connected or excluded.spotify_connected;

alter table public.user_profiles enable row level security;
alter table public.user_music_tastes enable row level security;

drop policy if exists "user_profiles_select_own" on public.user_profiles;
create policy "user_profiles_select_own"
on public.user_profiles
for select
using (auth.uid() = user_id);

drop policy if exists "user_profiles_insert_own" on public.user_profiles;
create policy "user_profiles_insert_own"
on public.user_profiles
for insert
with check (auth.uid() = user_id);

drop policy if exists "user_profiles_update_own" on public.user_profiles;
create policy "user_profiles_update_own"
on public.user_profiles
for update
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

drop policy if exists "user_music_tastes_select_own" on public.user_music_tastes;
create policy "user_music_tastes_select_own"
on public.user_music_tastes
for select
using (auth.uid() = user_id);

drop policy if exists "user_music_tastes_insert_own" on public.user_music_tastes;
create policy "user_music_tastes_insert_own"
on public.user_music_tastes
for insert
with check (auth.uid() = user_id);

drop policy if exists "user_music_tastes_update_own" on public.user_music_tastes;
create policy "user_music_tastes_update_own"
on public.user_music_tastes
for update
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

grant select, insert, update on public.user_profiles to authenticated;
grant select, insert, update on public.user_music_tastes to authenticated;

commit;