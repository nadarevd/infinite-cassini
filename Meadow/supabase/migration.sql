-- ============================================================
-- Meadow migration — extends the sound-seed Supabase schema
-- Run in the Supabase SQL editor. Idempotent where possible.
-- ============================================================

-- ---------- 1. Seeds: provider-agnostic columns ----------
-- sound-seed hardcoded Spotify; Meadow standardizes the payload.

alter table public.seeds add column if not exists provider text not null default 'previewCatalog';
alter table public.seeds add column if not exists provider_track_id text;
alter table public.seeds add column if not exists album_name text;
alter table public.seeds add column if not exists preview_url text;
alter table public.seeds add column if not exists genre text;

-- Backfill from the old Spotify column if it exists.
do $$
begin
  if exists (select 1 from information_schema.columns
             where table_name = 'seeds' and column_name = 'spotify_track_id') then
    update public.seeds
       set provider_track_id = coalesce(provider_track_id, spotify_track_id),
           provider = case when provider_track_id is null then 'spotify' else provider end;
  end if;
end $$;

-- Plain lat/lng generated from the PostGIS point, so clients never parse WKT.
alter table public.seeds add column if not exists lat double precision
  generated always as (st_y(location::geometry)) stored;
alter table public.seeds add column if not exists lng double precision
  generated always as (st_x(location::geometry)) stored;

-- ---------- 2. Profiles ----------

create table if not exists public.profiles (
  id uuid primary key,
  handle text unique not null,
  display_name text not null,
  bio text default '',
  avatar_symbol text default 'person.fill',
  banner_style text default 'meadow',
  marker_skin text default 'classic',
  is_premium boolean default false,
  created_at timestamptz default now()
);

-- ---------- 3. Social tables ----------

create table if not exists public.seed_likes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  seed_id uuid not null references public.seeds(id) on delete cascade,
  created_at timestamptz default now(),
  unique (user_id, seed_id)
);

create table if not exists public.seed_comments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  seed_id uuid not null references public.seeds(id) on delete cascade,
  text text not null check (char_length(text) <= 500),
  created_at timestamptz default now()
);

create table if not exists public.follows (
  id uuid primary key default gen_random_uuid(),
  follower_id uuid not null,
  followee_id uuid not null,
  created_at timestamptz default now(),
  unique (follower_id, followee_id),
  check (follower_id <> followee_id)
);

create index if not exists idx_seed_likes_seed on public.seed_likes(seed_id);
create index if not exists idx_seed_comments_seed on public.seed_comments(seed_id);
create index if not exists idx_follows_followee on public.follows(followee_id);

-- ---------- 4. Views ----------

create or replace view public.seed_comments_with_authors as
select c.id, c.seed_id, c.user_id, c.text, c.created_at,
       p.handle as author_handle,
       p.display_name as author_display_name
from public.seed_comments c
left join public.profiles p on p.id = c.user_id;

create or replace view public.profiles_with_stats as
select p.*,
       (select count(*) from public.seeds s where s.user_id = p.id) as seeds_planted,
       (select count(*) from public.collections c where c.user_id = p.id) as seeds_collected,
       (select count(*) from public.follows f where f.followee_id = p.id) as follower_count,
       (select count(*) from public.follows f where f.follower_id = p.id) as following_count
from public.profiles p;

-- ---------- 5. RPCs ----------

-- v2 of nearby_seeds: provider-agnostic payload + social counts + viewer flags.
create or replace function public.nearby_seeds_v2(
  in_lat double precision,
  in_lng double precision,
  in_radius_meters double precision,
  in_user_id uuid
)
returns table (
  id uuid, user_id uuid, provider text, provider_track_id text,
  track_name text, artist_name text, album_name text, album_art_url text,
  preview_url text, genre text, message text,
  lat double precision, lng double precision,
  created_at timestamptz, expires_at timestamptz,
  pick_ups bigint, like_count bigint, comment_count bigint,
  collected_by_me boolean, liked_by_me boolean
)
language sql stable as $$
  select s.id, s.user_id, s.provider, s.provider_track_id,
         s.track_name, s.artist_name, s.album_name, s.album_art_url,
         s.preview_url, s.genre, s.message,
         s.lat, s.lng, s.created_at, s.expires_at,
         (select count(*) from public.collections c where c.seed_id = s.id) as pick_ups,
         (select count(*) from public.seed_likes l where l.seed_id = s.id) as like_count,
         (select count(*) from public.seed_comments m where m.seed_id = s.id) as comment_count,
         exists(select 1 from public.collections c where c.seed_id = s.id and c.user_id = in_user_id) as collected_by_me,
         exists(select 1 from public.seed_likes l where l.seed_id = s.id and l.user_id = in_user_id) as liked_by_me
  from public.seeds s
  where s.expires_at > now()
    and st_dwithin(s.location,
                   st_setsrid(st_makepoint(in_lng, in_lat), 4326)::geography,
                   in_radius_meters);
$$;

create or replace function public.garden_planted(in_user_id uuid)
returns setof public.seeds
language sql stable as $$
  select * from public.seeds where user_id = in_user_id order by created_at desc;
$$;

-- Collected seeds for a user, annotated with the collection date.
create or replace function public.garden_collected(in_user_id uuid)
returns table (
  id uuid, user_id uuid, provider text, provider_track_id text,
  track_name text, artist_name text, album_name text, album_art_url text,
  preview_url text, genre text, message text,
  lat double precision, lng double precision,
  created_at timestamptz, expires_at timestamptz,
  collected_at timestamptz
)
language sql stable as $$
  select s.id, s.user_id, s.provider, s.provider_track_id,
         s.track_name, s.artist_name, s.album_name, s.album_art_url,
         s.preview_url, s.genre, s.message,
         s.lat, s.lng, s.created_at, s.expires_at,
         c.created_at as collected_at
  from public.collections c
  join public.seeds s on s.id = c.seed_id
  where c.user_id = in_user_id
  order by c.created_at desc;
$$;

-- ---------- 6. Row Level Security ----------
-- ⚠️ DEV-ONLY POLICIES. The Swift app currently connects as the anon role
-- (no auth yet — Sign in with Apple is the planned replacement for the old
-- Spotify OAuth). These policies allow anon read/write so you can test.
-- LOCK THESE DOWN before anything public: replace `true` with
-- `auth.uid() = user_id` style checks once Supabase Auth is wired in.

alter table public.profiles enable row level security;
alter table public.seed_likes enable row level security;
alter table public.seed_comments enable row level security;
alter table public.follows enable row level security;

drop policy if exists "dev profiles all" on public.profiles;
create policy "dev profiles all" on public.profiles for all using (true) with check (true);

drop policy if exists "dev likes all" on public.seed_likes;
create policy "dev likes all" on public.seed_likes for all using (true) with check (true);

drop policy if exists "dev comments all" on public.seed_comments;
create policy "dev comments all" on public.seed_comments for all using (true) with check (true);

drop policy if exists "dev follows all" on public.follows;
create policy "dev follows all" on public.follows for all using (true) with check (true);
