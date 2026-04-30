-- ============================================
-- SoundSeed Database Seeding Script
-- ============================================
-- Purpose: Populate test data for development
-- Usage: Run this in Supabase SQL Editor
-- ============================================

-- Clean existing seed data (optional - comment out if you want to keep existing data)
-- DELETE FROM public.seeds;
-- DELETE FROM public.users WHERE email LIKE '%test%';

-- ============================================
-- 1. PREP EXISTING AUTH USERS
-- ============================================
-- This script uses real auth.users rows that already exist in Supabase.
-- Sign in through the app at least once before running this script.

DO $$
DECLARE
	auth_user_count integer;
BEGIN
	SELECT COUNT(*) INTO auth_user_count FROM auth.users;

	IF auth_user_count = 0 THEN
		RAISE EXCEPTION 'seed_data.sql requires at least one row in auth.users. Sign in once in the app, then rerun this script.';
	END IF;
END $$;

DO $$
BEGIN
	IF EXISTS (
		SELECT 1
		FROM information_schema.tables
		WHERE table_schema = 'public' AND table_name = 'users'
	) THEN
		EXECUTE $sql$
			INSERT INTO public.users (id, email, username, avatar_url, created_at)
			SELECT
				users.id,
				COALESCE(users.email, CONCAT('seed-user-', users.id::text, '@soundseed.dev')),
				COALESCE(
					NULLIF(TRIM(users.raw_user_meta_data ->> 'preferred_username'), ''),
					NULLIF(TRIM(users.raw_user_meta_data ->> 'full_name'), ''),
					NULLIF(SPLIT_PART(COALESCE(users.email, ''), '@', 1), ''),
					'SoundSeed Explorer'
				),
				NULLIF(TRIM(users.raw_user_meta_data ->> 'avatar_url'), ''),
				COALESCE(users.created_at, timezone('utc', now()))
			FROM auth.users AS users
			ON CONFLICT (id) DO NOTHING;
		$sql$;
	END IF;
END $$;

DO $$
BEGIN
	IF EXISTS (
		SELECT 1
		FROM information_schema.tables
		WHERE table_schema = 'public' AND table_name = 'user_profiles'
	) THEN
		EXECUTE $sql$
			INSERT INTO public.user_profiles (
				user_id,
				display_name,
				avatar_url,
				spotify_connected,
				onboarding_completed,
				setup_completed_at
			)
			SELECT
				users.id,
				COALESCE(
					NULLIF(TRIM(users.raw_user_meta_data ->> 'full_name'), ''),
					NULLIF(TRIM(users.raw_user_meta_data ->> 'preferred_username'), ''),
					NULLIF(SPLIT_PART(COALESCE(users.email, ''), '@', 1), ''),
					'SoundSeed Explorer'
				),
				NULLIF(TRIM(users.raw_user_meta_data ->> 'avatar_url'), ''),
				COALESCE(users.raw_app_meta_data -> 'providers', '[]'::jsonb) ? 'spotify',
				false,
				null
			FROM auth.users AS users
			ON CONFLICT (user_id) DO NOTHING;
		$sql$;
	END IF;
END $$;

-- ============================================
-- 2. CREATE TEST SEEDS (Songs at various locations)
-- ============================================

-- CLUSTER 1: Downtown Toronto (Near your current location based on screenshot)
-- These should appear when testing from College Park area
WITH available_users AS (
	SELECT id, row_number() OVER (ORDER BY created_at, id) AS slot
	FROM auth.users
),
available_user_count AS (
	SELECT COUNT(*) AS total FROM available_users
),
seed_rows (
	owner_slot,
	spotify_track_id,
	track_name,
	artist_name,
	album_art_url,
	album_name,
	longitude,
	latitude,
	message,
	created_at
) AS (
	VALUES
		(1, '3n3Ppam7vgaVa1iaRUc9Lp', 'Mr. Brightside', 'The Killers', 'https://i.scdn.co/image/ab67616d0000b273ccdddd46119a4ff53eaf1f5d', 'Hot Fuss', -79.3874, 43.6626, 'Classic indie rock at College Park! 🎸', NOW() - INTERVAL '2 hours'),
		(2, '0VjIjW4GlUZAMYd2vXMi3b', 'Blinding Lights', 'The Weeknd', 'https://i.scdn.co/image/ab67616d0000b2738863bc11d2aa12b54f5aeb36', 'After Hours', -79.3788, 43.6577, 'Toronto vibes at TMU 🌃', NOW() - INTERVAL '1 day'),
		(1, '7qiZfU4dY1lWllzX7mPBI3', 'Shape of You', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b273ba5db46f4b838ef6027e6f96', '÷ (Deluxe)', -79.3807, 43.6544, 'Shopping soundtrack 🛍️', NOW() - INTERVAL '3 hours'),
		(3, '09CtPGIpYB4BrO8qb1RGsF', 'As It Was', 'Harry Styles', 'https://i.scdn.co/image/ab67616d0000b2732e8ed79e177ff6011076f5f0', 'Harry''s House', -79.3849, 43.6529, 'City Hall vibes 🏛️', NOW() - INTERVAL '5 hours'),
		(2, '3WMj8moIAXJhHsyLaqIIHI', 'Levitating', 'Dua Lipa', 'https://i.scdn.co/image/ab67616d0000b273be841ba4bc24340152e3a79a', 'Future Nostalgia', -79.4163, 43.7615, 'North York Center vibes 🌆', NOW() - INTERVAL '1 day'),
		(3, '4iV5W9uYEdYUVa79Axb7Rh', 'Shivers', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b2732cd9318193c9b218e0c03f16', '=', -79.2377, 43.7731, 'Scarborough Town Centre 🎵', NOW() - INTERVAL '2 days'),
		(4, '1r9xUipOqQbjKAiGBcz4H9', 'Heat Waves', 'Glass Animals', 'https://i.scdn.co/image/ab67616d0000b273608367c8340e3e9a5d8f6da4', 'Dreamland', -79.5937, 43.5890, 'Square One energy 🔥', NOW() - INTERVAL '3 days'),
		(1, '2takcwOaAZWiXQijPHIx7B', 'Anti-Hero', 'Taylor Swift', 'https://i.scdn.co/image/ab67616d0000b273bb54dde68cd23e2a268ae0f5', 'Midnights', -79.3832, 43.6532, 'Walking around downtown 🚶', NOW() - INTERVAL '30 minutes'),
		(2, '5Z01UMMf7V1o0MzF86s6WJ', 'Someone Like You', 'Adele', 'https://i.scdn.co/image/ab67616d0000b2732118bf9b198b05a95ded6300', '21', -79.3900, 43.6600, 'Evening walk 🌙', NOW() - INTERVAL '6 hours')
)
INSERT INTO public.seeds (
	user_id,
	spotify_track_id,
	track_name,
	artist_name,
	album_art_url,
	album_name,
	location,
	message,
	created_at
)
SELECT
	owner.id,
	seed_rows.spotify_track_id,
	seed_rows.track_name,
	seed_rows.artist_name,
	seed_rows.album_art_url,
	seed_rows.album_name,
	ST_SetSRID(ST_MakePoint(seed_rows.longitude, seed_rows.latitude), 4326)::geography,
	seed_rows.message,
	seed_rows.created_at
FROM seed_rows
CROSS JOIN available_user_count
JOIN available_users AS owner
	ON owner.slot = ((seed_rows.owner_slot - 1) % available_user_count.total) + 1;

-- ============================================
-- 3. VERIFICATION QUERIES
-- ============================================
-- Run these to verify the data is loaded correctly

-- Check total seeds created
-- SELECT COUNT(*) as total_seeds FROM public.seeds;

-- Check seeds near College Park (within 5km radius)
-- Should return ~7-8 seeds
-- SELECT COUNT(*) FROM nearby_seeds(43.6626, -79.3874, 5000);

-- Check seeds near College Park (within 1km radius) 
-- Should return fewer seeds
-- SELECT COUNT(*) FROM nearby_seeds(43.6626, -79.3874, 1000);

-- View all seeds with distances from College Park
-- SELECT 
--   track_name, 
--   artist_name,
--   ST_Distance(
--     location, 
--     ST_SetSRID(ST_MakePoint(-79.3874, 43.6626), 4326)::geography
--   ) / 1000 as distance_km
-- FROM public.seeds
-- ORDER BY distance_km;
