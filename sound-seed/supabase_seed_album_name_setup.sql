-- ============================================
-- SoundSeed seed album-name setup
-- ============================================
-- Purpose:
-- 1. Persist album_name on public.seeds
-- 2. Persist preview_url on public.seeds
-- 3. Return album_name and preview_url from nearby_seeds so map modals can render them
--
-- Usage: Run this in Supabase SQL Editor

ALTER TABLE public.seeds
ADD COLUMN IF NOT EXISTS album_name text;

ALTER TABLE public.seeds
ADD COLUMN IF NOT EXISTS preview_url text;

DROP FUNCTION IF EXISTS public.nearby_seeds(double precision, double precision, double precision);

CREATE FUNCTION public.nearby_seeds(
  lat double precision,
  long double precision,
  radius_meters double precision
)
RETURNS TABLE (
  id uuid,
  user_id uuid,
  spotify_track_id text,
  track_name text,
  artist_name text,
  album_art_url text,
  album_name text,
  preview_url text,
  author_display_name text,
  author_avatar_url text,
  message text,
  location text,
  created_at timestamptz,
  expires_at timestamptz,
  pick_ups integer
)
LANGUAGE sql
STABLE
AS $$
  SELECT
    seeds.id,
    seeds.user_id,
    seeds.spotify_track_id,
    seeds.track_name,
    seeds.artist_name,
    seeds.album_art_url,
    seeds.album_name,
    seeds.preview_url,
    user_profiles.display_name AS author_display_name,
    user_profiles.avatar_url AS author_avatar_url,
    seeds.message,
    ST_AsText(seeds.location::geometry) AS location,
    seeds.created_at,
    seeds.expires_at,
    COUNT(collections.id)::integer AS pick_ups
  FROM public.seeds
  LEFT JOIN public.user_profiles
    ON user_profiles.user_id = seeds.user_id
  LEFT JOIN public.collections
    ON collections.seed_id = seeds.id
  WHERE ST_DWithin(
    seeds.location,
    ST_SetSRID(ST_MakePoint(long, lat), 4326)::geography,
    radius_meters
  )
    AND (seeds.expires_at IS NULL OR seeds.expires_at > now())
  GROUP BY
    seeds.id,
    seeds.user_id,
    seeds.spotify_track_id,
    seeds.track_name,
    seeds.artist_name,
    seeds.album_art_url,
    seeds.album_name,
    seeds.preview_url,
    user_profiles.display_name,
    user_profiles.avatar_url,
    seeds.message,
    seeds.location,
    seeds.created_at,
    seeds.expires_at
  ORDER BY ST_Distance(
    seeds.location,
    ST_SetSRID(ST_MakePoint(long, lat), 4326)::geography
  ) ASC;
$$;

GRANT EXECUTE ON FUNCTION public.nearby_seeds(double precision, double precision, double precision)
TO anon, authenticated;