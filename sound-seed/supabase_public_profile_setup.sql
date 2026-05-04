-- ============================================
-- SoundSeed Public Profile Upgrade
-- ============================================
-- Run this after supabase_onboarding_setup.sql on existing projects
-- to add the public_profiles table used by the new Profile surface.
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

create or replace function public.make_profile_handle(source_text text, source_user_id uuid)
returns text
language plpgsql
as $$
declare
  base_handle text;
begin
  base_handle := trim(both '-' from regexp_replace(lower(coalesce(source_text, '')), '[^a-z0-9]+', '-', 'g'));

  if base_handle = '' then
    base_handle := 'listener';
  end if;

  return left(base_handle, 24) || '-' || left(source_user_id::text, 6);
end;
$$;

create table if not exists public.public_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  handle text not null,
  display_name text not null,
  avatar_url text,
  banner_url text,
  status_text text,
  bio text,
  favorite_albums jsonb not null default '[]'::jsonb,
  provider_connections text[] not null default '{}',
  show_provider_connections boolean not null default true,
  joined_at timestamptz not null default timezone('utc', now()),
  created_at timestamptz not null default timezone('utc', now()),
  updated_at timestamptz not null default timezone('utc', now()),
  constraint public_profiles_display_name_check check (char_length(trim(display_name)) >= 2),
  constraint public_profiles_handle_check check (char_length(trim(handle)) between 3 and 32),
  constraint public_profiles_status_length_check check (status_text is null or char_length(status_text) <= 80),
  constraint public_profiles_bio_length_check check (bio is null or char_length(bio) <= 280),
  constraint public_profiles_favorite_albums_check check (
    jsonb_typeof(favorite_albums) = 'array' and jsonb_array_length(favorite_albums) <= 5
  )
);

alter table public.public_profiles
add column if not exists favorite_albums jsonb not null default '[]'::jsonb;

alter table public.public_profiles
drop column if exists featured_badges;

create table if not exists public.profile_follows (
  follower_user_id uuid not null references auth.users (id) on delete cascade,
  following_user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default timezone('utc', now()),
  primary key (follower_user_id, following_user_id),
  constraint profile_follows_no_self_follow check (follower_user_id <> following_user_id)
);

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'profile-media',
  'profile-media',
  true,
  5242880,
  array['image/png', 'image/jpeg', 'image/webp', 'image/gif']
)
on conflict (id) do update
set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create unique index if not exists public_profiles_handle_key on public.public_profiles (handle);
create index if not exists profile_follows_following_user_idx on public.profile_follows (following_user_id);
create index if not exists profile_follows_follower_user_idx on public.profile_follows (follower_user_id);

drop trigger if exists public_profiles_set_updated_at on public.public_profiles;
create trigger public_profiles_set_updated_at
before update on public.public_profiles
for each row
execute function public.set_row_updated_at();

insert into public.public_profiles (
  user_id,
  handle,
  display_name,
  avatar_url,
  favorite_albums,
  provider_connections,
  joined_at
)
select
  users.id,
  public.make_profile_handle(
    coalesce(
      nullif(trim(profiles.display_name), ''),
      nullif(trim(users.raw_user_meta_data ->> 'full_name'), ''),
      nullif(split_part(coalesce(users.email, ''), '@', 1), ''),
      'SoundSeed Explorer'
    ),
    users.id
  ),
  coalesce(
    nullif(trim(profiles.display_name), ''),
    nullif(trim(users.raw_user_meta_data ->> 'full_name'), ''),
    nullif(split_part(coalesce(users.email, ''), '@', 1), ''),
    'SoundSeed Explorer'
  ),
  coalesce(
    nullif(trim(profiles.avatar_url), ''),
    nullif(trim(users.raw_user_meta_data ->> 'avatar_url'), '')
  ),
  coalesce(existing_public_profiles.favorite_albums, '[]'::jsonb),
  case
    when coalesce(users.raw_app_meta_data -> 'providers', '[]'::jsonb) ? 'spotify' then array['spotify']::text[]
    else '{}'::text[]
  end,
  coalesce(users.created_at, profiles.created_at, timezone('utc', now()))
from auth.users as users
left join public.user_profiles as profiles on profiles.user_id = users.id
left join public.public_profiles as existing_public_profiles on existing_public_profiles.user_id = users.id
on conflict (user_id) do update
set
  handle = public.public_profiles.handle,
  display_name = public.public_profiles.display_name,
  avatar_url = coalesce(public.public_profiles.avatar_url, excluded.avatar_url),
  favorite_albums = coalesce(public.public_profiles.favorite_albums, excluded.favorite_albums),
  provider_connections = case
    when array_length(public.public_profiles.provider_connections, 1) is null then excluded.provider_connections
    else public.public_profiles.provider_connections
  end,
  joined_at = coalesce(public.public_profiles.joined_at, excluded.joined_at);

alter table public.public_profiles enable row level security;
alter table public.profile_follows enable row level security;

drop policy if exists "public_profiles_select_all" on public.public_profiles;
create policy "public_profiles_select_all"
on public.public_profiles
for select
using (true);

drop policy if exists "public_profiles_insert_own" on public.public_profiles;
create policy "public_profiles_insert_own"
on public.public_profiles
for insert
with check (auth.uid() = user_id);

drop policy if exists "public_profiles_update_own" on public.public_profiles;
create policy "public_profiles_update_own"
on public.public_profiles
for update
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

drop policy if exists "profile_follows_select_all" on public.profile_follows;
create policy "profile_follows_select_all"
on public.profile_follows
for select
using (true);

drop policy if exists "profile_follows_insert_own" on public.profile_follows;
create policy "profile_follows_insert_own"
on public.profile_follows
for insert
to authenticated
with check (
  auth.uid() = follower_user_id
  and follower_user_id <> following_user_id
);

drop policy if exists "profile_follows_delete_own" on public.profile_follows;
create policy "profile_follows_delete_own"
on public.profile_follows
for delete
to authenticated
using (auth.uid() = follower_user_id);

drop policy if exists "profile_media_public_read" on storage.objects;
create policy "profile_media_public_read"
on storage.objects
for select
using (bucket_id = 'profile-media');

drop policy if exists "profile_media_insert_own" on storage.objects;
create policy "profile_media_insert_own"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'profile-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "profile_media_update_own" on storage.objects;
create policy "profile_media_update_own"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'profile-media'
  and (storage.foldername(name))[1] = auth.uid()::text
)
with check (
  bucket_id = 'profile-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "profile_media_delete_own" on storage.objects;
create policy "profile_media_delete_own"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'profile-media'
  and (storage.foldername(name))[1] = auth.uid()::text
);

grant select on public.public_profiles to anon, authenticated;
grant insert, update on public.public_profiles to authenticated;
grant select on public.profile_follows to anon, authenticated;
grant insert, delete on public.profile_follows to authenticated;

commit;