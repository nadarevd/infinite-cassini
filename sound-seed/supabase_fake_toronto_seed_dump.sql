-- ============================================
-- SoundSeed Toronto Fake User + Seed Dump
-- ============================================
-- Purpose:
-- 1. Create 50 fake auth/profile users for authored seed content.
-- 2. Create 240 fake seeds clustered around Yonge & Gerrard
--    and Sankofa Square.
-- 3. Be rerunnable by deleting only this script's prior demo rows.
--
-- Notes:
-- - Run this in the Supabase SQL editor.
-- - This is for content seeding, not for validating fake-user sign-in flows.
-- - Assumes your SoundSeed schema already exists.
-- - Uses deterministic fake user ids so the dump can be rerun without temp tables.

begin;

create extension if not exists pgcrypto;

do $$
begin
  if not exists (
    select 1
    from information_schema.tables
    where table_schema = 'auth' and table_name = 'users'
  ) then
    raise exception 'auth.users is missing. Run the Supabase auth/schema setup first.';
  end if;

  if not exists (
    select 1
    from information_schema.tables
    where table_schema = 'public' and table_name = 'user_profiles'
  ) then
    raise exception 'public.user_profiles is missing. Run supabase_onboarding_setup.sql first.';
  end if;

  if not exists (
    select 1
    from information_schema.tables
    where table_schema = 'public' and table_name = 'public_profiles'
  ) then
    raise exception 'public.public_profiles is missing. Run supabase_onboarding_setup.sql or supabase_public_profile_setup.sql first.';
  end if;

  if not exists (
    select 1
    from information_schema.tables
    where table_schema = 'public' and table_name = 'seeds'
  ) then
    raise exception 'public.seeds is missing. Run the base SoundSeed schema first.';
  end if;
end $$;

alter table public.seeds
add column if not exists album_name text;

delete from public.collections
where user_id in (
    select id
    from auth.users
    where email like 'soundseed-demo-user-%@soundseed.local'
  )
   or seed_id in (
     select id
     from public.seeds
     where user_id in (
       select id
       from auth.users
       where email like 'soundseed-demo-user-%@soundseed.local'
     )
   );

delete from public.profile_follows
where follower_user_id in (
    select id
    from auth.users
    where email like 'soundseed-demo-user-%@soundseed.local'
  )
   or following_user_id in (
    select id
    from auth.users
    where email like 'soundseed-demo-user-%@soundseed.local'
  );

delete from public.seeds
where user_id in (
  select id
  from auth.users
  where email like 'soundseed-demo-user-%@soundseed.local'
);

delete from auth.users
where email like 'soundseed-demo-user-%@soundseed.local';

insert into auth.users (
  instance_id,
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
with fake_users as (
  with base as (
    select
      gs as idx,
      md5(format('soundseed-demo-user-%s', lpad(gs::text, 3, '0'))) as user_hash,
      (array[
        'Avery', 'Jordan', 'Maya', 'Theo', 'Zara', 'Luca', 'Naomi', 'Elias', 'Priya', 'Felix',
        'Sora', 'Quinn', 'Nora', 'Kian', 'Ayla', 'Jonah', 'Miri', 'Owen', 'Talia', 'Nico',
        'Leila', 'Mateo', 'Aria', 'Rohan', 'Ivy'
      ])[1 + ((gs - 1) % 25)] as first_name,
      (array[
        'Carter', 'Bennett', 'Flores', 'Singh', 'Kim', 'Hassan', 'Brooks', 'Park', 'Moreau', 'Silva',
        'Morgan', 'Patel', 'Reed', 'Okafor', 'Nguyen', 'Clarke', 'Rossi', 'Tanaka', 'Ahmed', 'Rivera',
        'Dawson', 'Lin', 'Hughes', 'Costa', 'Bell'
      ])[1 + (((gs * 7) - 1) % 25)] as last_name,
      timezone('utc', now()) - make_interval(days => (18 + (gs * 4))::int) as created_at
    from generate_series(1, 50) as gs
  )
  select
    idx,
    format(
      '%s-%s-%s-%s-%s',
      substr(user_hash, 1, 8),
      substr(user_hash, 9, 4),
      substr(user_hash, 13, 4),
      substr(user_hash, 17, 4),
      substr(user_hash, 21, 12)
    )::uuid as user_id,
    format('soundseed-demo-user-%s@soundseed.local', lpad(idx::text, 3, '0')) as email,
    first_name,
    last_name,
    first_name || ' ' || last_name as display_name,
    left(
      regexp_replace(
        lower(first_name || '-' || last_name || '-' || lpad(idx::text, 3, '0')),
        '[^a-z0-9-]+',
        '',
        'g'
      ),
      32
    ) as handle,
    format(
      'https://api.dicebear.com/9.x/shapes/svg?seed=%s',
      regexp_replace(lower(first_name || '-' || last_name || '-' || idx::text), '[^a-z0-9-]+', '-', 'g')
    ) as avatar_url,
    created_at,
    date '1988-01-01' + (((idx * 97) % 9000))::int as birthdate
  from base
)
select
  '00000000-0000-0000-0000-000000000000'::uuid,
  user_id,
  'authenticated',
  'authenticated',
  email,
  crypt('soundseed-demo-password', gen_salt('bf')),
  created_at,
  jsonb_build_object('provider', 'email', 'providers', jsonb_build_array('email')),
  jsonb_build_object(
    'full_name', display_name,
    'first_name', first_name,
    'last_name', last_name,
    'avatar_url', avatar_url,
    'preferred_username', handle,
    'birthdate', birthdate::text
  ),
  created_at,
  timezone('utc', now())
from fake_users;

insert into public.user_profiles (
  user_id,
  display_name,
  first_name,
  last_name,
  birthdate,
  avatar_url,
  spotify_connected,
  onboarding_completed,
  setup_completed_at,
  created_at,
  updated_at
)
with fake_users as (
  with base as (
    select
      gs as idx,
      md5(format('soundseed-demo-user-%s', lpad(gs::text, 3, '0'))) as user_hash,
      (array[
        'Avery', 'Jordan', 'Maya', 'Theo', 'Zara', 'Luca', 'Naomi', 'Elias', 'Priya', 'Felix',
        'Sora', 'Quinn', 'Nora', 'Kian', 'Ayla', 'Jonah', 'Miri', 'Owen', 'Talia', 'Nico',
        'Leila', 'Mateo', 'Aria', 'Rohan', 'Ivy'
      ])[1 + ((gs - 1) % 25)] as first_name,
      (array[
        'Carter', 'Bennett', 'Flores', 'Singh', 'Kim', 'Hassan', 'Brooks', 'Park', 'Moreau', 'Silva',
        'Morgan', 'Patel', 'Reed', 'Okafor', 'Nguyen', 'Clarke', 'Rossi', 'Tanaka', 'Ahmed', 'Rivera',
        'Dawson', 'Lin', 'Hughes', 'Costa', 'Bell'
      ])[1 + (((gs * 7) - 1) % 25)] as last_name,
      timezone('utc', now()) - make_interval(days => (18 + (gs * 4))::int) as created_at
    from generate_series(1, 50) as gs
  )
  select
    idx,
    format(
      '%s-%s-%s-%s-%s',
      substr(user_hash, 1, 8),
      substr(user_hash, 9, 4),
      substr(user_hash, 13, 4),
      substr(user_hash, 17, 4),
      substr(user_hash, 21, 12)
    )::uuid as user_id,
    first_name,
    last_name,
    first_name || ' ' || last_name as display_name,
    format(
      'https://api.dicebear.com/9.x/shapes/svg?seed=%s',
      regexp_replace(lower(first_name || '-' || last_name || '-' || idx::text), '[^a-z0-9-]+', '-', 'g')
    ) as avatar_url,
    created_at,
    date '1988-01-01' + (((idx * 97) % 9000))::int as birthdate
  from base
)
select
  user_id,
  display_name,
  first_name,
  last_name,
  birthdate,
  avatar_url,
  false,
  true,
  created_at + interval '6 hours',
  created_at,
  timezone('utc', now())
from fake_users
on conflict (user_id) do update
set
  display_name = excluded.display_name,
  first_name = excluded.first_name,
  last_name = excluded.last_name,
  birthdate = excluded.birthdate,
  avatar_url = excluded.avatar_url,
  spotify_connected = excluded.spotify_connected,
  onboarding_completed = excluded.onboarding_completed,
  setup_completed_at = excluded.setup_completed_at,
  updated_at = timezone('utc', now());

insert into public.public_profiles (
  user_id,
  handle,
  display_name,
  avatar_url,
  status_text,
  bio,
  favorite_albums,
  provider_connections,
  show_provider_connections,
  joined_at,
  created_at,
  updated_at
)
with fake_users as (
  with base as (
    select
      gs as idx,
      md5(format('soundseed-demo-user-%s', lpad(gs::text, 3, '0'))) as user_hash,
      (array[
        'Avery', 'Jordan', 'Maya', 'Theo', 'Zara', 'Luca', 'Naomi', 'Elias', 'Priya', 'Felix',
        'Sora', 'Quinn', 'Nora', 'Kian', 'Ayla', 'Jonah', 'Miri', 'Owen', 'Talia', 'Nico',
        'Leila', 'Mateo', 'Aria', 'Rohan', 'Ivy'
      ])[1 + ((gs - 1) % 25)] as first_name,
      (array[
        'Carter', 'Bennett', 'Flores', 'Singh', 'Kim', 'Hassan', 'Brooks', 'Park', 'Moreau', 'Silva',
        'Morgan', 'Patel', 'Reed', 'Okafor', 'Nguyen', 'Clarke', 'Rossi', 'Tanaka', 'Ahmed', 'Rivera',
        'Dawson', 'Lin', 'Hughes', 'Costa', 'Bell'
      ])[1 + (((gs * 7) - 1) % 25)] as last_name,
      timezone('utc', now()) - make_interval(days => (18 + (gs * 4))::int) as created_at
    from generate_series(1, 50) as gs
  )
  select
    idx,
    format(
      '%s-%s-%s-%s-%s',
      substr(user_hash, 1, 8),
      substr(user_hash, 9, 4),
      substr(user_hash, 13, 4),
      substr(user_hash, 17, 4),
      substr(user_hash, 21, 12)
    )::uuid as user_id,
    first_name || ' ' || last_name as display_name,
    left(
      regexp_replace(
        lower(first_name || '-' || last_name || '-' || lpad(idx::text, 3, '0')),
        '[^a-z0-9-]+',
        '',
        'g'
      ),
      32
    ) as handle,
    format(
      'https://api.dicebear.com/9.x/shapes/svg?seed=%s',
      regexp_replace(lower(first_name || '-' || last_name || '-' || idx::text), '[^a-z0-9-]+', '-', 'g')
    ) as avatar_url,
    (array[
      'Downtown crate digger',
      'Walking playlist curator',
      'Streetcar headphone critic',
      'Night-drive hook collector',
      'Campus loop soundtracker',
      'Rush-hour melody chaser',
      'Late-shift listener',
      'Coffee-run repeater',
      'Side-street synth fan',
      'Weekend wander selector'
    ])[1 + ((idx - 1) % 10)] as status_text,
    (array[
      'Collecting city sounds between office towers and late-night ramen stops.',
      'Mostly planting hooks for people who walk too fast to Shazam them.',
      'Downtown Toronto playlists, soft chaos, and songs worth looping.',
      'Seed drops for rainy sidewalks, neon signs, and long crosswalk waits.',
      'Curating tracks for subway exits, food runs, and after-class detours.',
      'Planting a mix of big choruses, comfort songs, and commute resets.',
      'Leaving behind songs that feel best somewhere between errands and midnight.',
      'Trying to make every block between Gerrard and Dundas sound better.',
      'If the city is loud, the playlist should still win.',
      'Dropping repeat-worthy tracks around downtown one corner at a time.'
    ])[1 + ((idx - 1) % 10)] as bio,
    created_at
  from base
)
select
  user_id,
  handle,
  display_name,
  avatar_url,
  status_text,
  bio,
  '[]'::jsonb,
  '{}'::text[],
  false,
  created_at,
  created_at,
  timezone('utc', now())
from fake_users
on conflict (user_id) do update
set
  handle = excluded.handle,
  display_name = excluded.display_name,
  avatar_url = excluded.avatar_url,
  status_text = excluded.status_text,
  bio = excluded.bio,
  favorite_albums = excluded.favorite_albums,
  provider_connections = excluded.provider_connections,
  show_provider_connections = excluded.show_provider_connections,
  joined_at = excluded.joined_at,
  updated_at = timezone('utc', now());

insert into public.seeds (
  user_id,
  spotify_track_id,
  track_name,
  artist_name,
  album_art_url,
  album_name,
  location,
  message,
  created_at,
  expires_at
)
with fake_users as (
  with base as (
    select
      gs as idx,
      md5(format('soundseed-demo-user-%s', lpad(gs::text, 3, '0'))) as user_hash
    from generate_series(1, 50) as gs
  )
  select
    idx,
    format(
      '%s-%s-%s-%s-%s',
      substr(user_hash, 1, 8),
      substr(user_hash, 9, 4),
      substr(user_hash, 13, 4),
      substr(user_hash, 17, 4),
      substr(user_hash, 21, 12)
    )::uuid as user_id
  from base
),
track_catalog as (
  select *
  from (
    values
      (1, '3n3Ppam7vgaVa1iaRUc9Lp', 'Mr. Brightside', 'The Killers', 'https://i.scdn.co/image/ab67616d0000b273ccdddd46119a4ff53eaf1f5d', 'Hot Fuss'),
      (2, '0VjIjW4GlUZAMYd2vXMi3b', 'Blinding Lights', 'The Weeknd', 'https://i.scdn.co/image/ab67616d0000b2738863bc11d2aa12b54f5aeb36', 'After Hours'),
      (3, '7qiZfU4dY1lWllzX7mPBI3', 'Shape of You', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b273ba5db46f4b838ef6027e6f96', '÷ (Deluxe)'),
      (4, '09CtPGIpYB4BrO8qb1RGsF', 'As It Was', 'Harry Styles', 'https://i.scdn.co/image/ab67616d0000b2732e8ed79e177ff6011076f5f0', 'Harry''s House'),
      (5, '3WMj8moIAXJhHsyLaqIIHI', 'Levitating', 'Dua Lipa', 'https://i.scdn.co/image/ab67616d0000b273be841ba4bc24340152e3a79a', 'Future Nostalgia'),
      (6, '4iV5W9uYEdYUVa79Axb7Rh', 'Shivers', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b2732cd9318193c9b218e0c03f16', '='),
      (7, '1r9xUipOqQbjKAiGBcz4H9', 'Heat Waves', 'Glass Animals', 'https://i.scdn.co/image/ab67616d0000b273608367c8340e3e9a5d8f6da4', 'Dreamland'),
      (8, '2takcwOaAZWiXQijPHIx7B', 'Anti-Hero', 'Taylor Swift', 'https://i.scdn.co/image/ab67616d0000b273bb54dde68cd23e2a268ae0f5', 'Midnights'),
      (9, '5Z01UMMf7V1o0MzF86s6WJ', 'Someone Like You', 'Adele', 'https://i.scdn.co/image/ab67616d0000b2732118bf9b198b05a95ded6300', '21')
  ) as tracks(slot, spotify_track_id, track_name, artist_name, album_art_url, album_name)
),
cluster_centers as (
  select *
  from (
    values
      ('Yonge & Gerrard', -79.38175::double precision, 43.65810::double precision, 120, 220.0::double precision),
      ('Sankofa Square', -79.38026::double precision, 43.65603::double precision, 120, 180.0::double precision)
  ) as centers(cluster_name, center_lng, center_lat, seed_count, max_radius_meters)
),
generated as (
  select
    row_number() over (order by cluster_name, seed_idx) as seed_no,
    cluster_name,
    center_lng,
    center_lat,
    sqrt(random()) * max_radius_meters as radius_meters,
    random() * 2 * pi() as angle
  from cluster_centers
  cross join lateral generate_series(1, seed_count) as seed_idx
),
seed_points as (
  select
    seed_no,
    cluster_name,
    center_lng + ((radius_meters * sin(angle)) / (111111.0 * cos(radians(center_lat)))) as longitude,
    center_lat + ((radius_meters * cos(angle)) / 111111.0) as latitude
  from generated
),
track_total as (
  select count(*) as total from track_catalog
)
select
  fake_users.user_id,
  track.spotify_track_id,
  track.track_name,
  track.artist_name,
  track.album_art_url,
  track.album_name,
  st_setsrid(st_makepoint(seed_points.longitude, seed_points.latitude), 4326)::geography,
  format(
    '%s near %s. Demo seed %s.',
    (array[
      'Late-night walk soundtrack',
      'Streetcar headphones on',
      'Coffee run repeat',
      'Crosswalk anthem',
      'Downtown loop energy',
      'Campus break favorite',
      'Window-seat city pop',
      'After-class earworm',
      'Rainy sidewalk replay',
      'Neon hour soundtrack',
      'Rush-hour comfort track',
      'Weekend wander pick'
    ])[1 + ((seed_points.seed_no - 1) % 12)],
    seed_points.cluster_name,
    lpad(seed_points.seed_no::text, 3, '0')
  ),
  timezone('utc', now()) - make_interval(
    hours => (((seed_points.seed_no * 5) % 240))::int,
    mins => (((seed_points.seed_no * 11) % 60))::int
  ),
  case
    when seed_points.seed_no % 7 = 0 then timezone('utc', now()) + make_interval(days => (2 + (seed_points.seed_no % 9))::int)
    else null
  end
from seed_points
cross join track_total
join fake_users
  on fake_users.idx = 1 + ((seed_points.seed_no * 7 - 1) % 50)
join track_catalog as track
  on track.slot = 1 + ((seed_points.seed_no * 5 - 1) % track_total.total);

do $$
declare
  fake_user_total integer;
  fake_seed_total integer;
begin
  select count(*)
  into fake_user_total
  from auth.users
  where email like 'soundseed-demo-user-%@soundseed.local';

  select count(*)
  into fake_seed_total
  from public.seeds
  where user_id in (
    select id
    from auth.users
    where email like 'soundseed-demo-user-%@soundseed.local'
  );

  raise notice 'SoundSeed demo dump complete: % fake users and % fake seeds created.', fake_user_total, fake_seed_total;
end $$;

commit;

-- Verification ideas:
-- select count(*) from auth.users where email like 'soundseed-demo-user-%@soundseed.local';
-- select count(*) from public.seeds where user_id in (
--   select id from auth.users where email like 'soundseed-demo-user-%@soundseed.local'
-- );
-- select count(*) from nearby_seeds(43.65810, -79.38175, 1000);
-- select count(*) from nearby_seeds(43.65603, -79.38026, 1000);