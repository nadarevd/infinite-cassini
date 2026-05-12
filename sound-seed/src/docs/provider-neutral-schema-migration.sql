begin;

-- 1) Add provider-neutral columns to seeds.
alter table public.seeds
    add column if not exists provider_id text,
    add column if not exists provider_track_id text;

-- 2) Backfill from legacy Spotify column while it still exists.
update public.seeds
set provider_id = coalesce(provider_id, 'youtube')
where provider_id is null;

update public.seeds
set provider_track_id = coalesce(provider_track_id, spotify_track_id)
where provider_track_id is null;

-- 3) Enforce provider-neutral integrity.
alter table public.seeds
    alter column provider_id set not null,
    alter column provider_track_id set not null;

alter table public.seeds
    drop constraint if exists seeds_provider_id_check;

alter table public.seeds
    add constraint seeds_provider_id_check
    check (provider_id in ('youtube', 'soundcloud', 'apple-music', 'massive-music'));

-- 4) Ensure nearby_seeds no longer depends on spotify_track_id and returns provider-neutral fields.
create or replace function public.nearby_seeds(
    lat double precision,
    long double precision,
    radius_meters integer default 1000
)
returns table (
    id uuid,
    user_id uuid,
    provider_id text,
    provider_track_id text,
    track_name text,
    artist_name text,
    album_art_url text,
    album_name text,
    preview_url text,
    message text,
    location text,
    created_at timestamptz,
    expires_at timestamptz,
    pick_ups bigint,
    is_collected boolean,
    is_placed boolean,
    author_display_name text,
    author_avatar_url text
)
language sql
security definer
set search_path = public
as $$
    select
        s.id,
        s.user_id,
        s.provider_id,
        s.provider_track_id,
        s.track_name,
        s.artist_name,
        s.album_art_url,
        s.album_name,
        s.preview_url,
        s.message,
        st_astext(s.location::geometry) as location,
        s.created_at,
        s.expires_at,
        count(c.id)::bigint as pick_ups,
        exists (
            select 1
            from public.collections c2
            where c2.seed_id = s.id
              and c2.user_id = auth.uid()
        ) as is_collected,
        s.user_id = auth.uid() as is_placed,
        pp.display_name as author_display_name,
        pp.avatar_url as author_avatar_url
    from public.seeds s
    left join public.collections c
        on c.seed_id = s.id
    left join public.public_profiles pp
        on pp.user_id = s.user_id
    where st_dwithin(
        s.location,
        st_setsrid(st_makepoint(long, lat), 4326)::geography,
        radius_meters
    )
      and (s.expires_at is null or s.expires_at > now())
    group by s.id, pp.display_name, pp.avatar_url
    order by s.created_at desc;
$$;

-- 5) Remove Spotify-specific columns.
alter table public.seeds
    drop column if exists spotify_track_id;

alter table public.user_profiles
    drop column if exists spotify_connected;

commit;
