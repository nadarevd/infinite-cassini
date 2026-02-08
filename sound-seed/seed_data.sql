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
-- 1. CREATE TEST USERS
-- ============================================
-- Note: These users won't have actual Spotify auth, but they'll exist in public.users
-- so we can create seeds attributed to them

INSERT INTO public.users (id, email, username, avatar_url, created_at) VALUES
-- Test User 1: Downtown Toronto
('11111111-1111-1111-1111-111111111111', 'test1@soundseed.dev', 'TorontoMusicLover', 'https://i.pravatar.cc/150?img=1', NOW()),
-- Test User 2: North York
('22222222-2222-2222-2222-222222222222', 'test2@soundseed.dev', 'NorthYorkBeats', 'https://i.pravatar.cc/150?img=2', NOW()),
-- Test User 3: Scarborough
('33333333-3333-3333-3333-333333333333', 'test3@soundseed.dev', 'ScarboroughSounds', 'https://i.pravatar.cc/150?img=3', NOW()),
-- Test User 4: Mississauga (far west)
('44444444-4444-4444-4444-444444444444', 'test4@soundseed.dev', 'MississaugaMusic', 'https://i.pravatar.cc/150?img=4', NOW())
ON CONFLICT (id) DO NOTHING;

-- ============================================
-- 2. CREATE TEST SEEDS (Songs at various locations)
-- ============================================

-- CLUSTER 1: Downtown Toronto (Near your current location based on screenshot)
-- These should appear when testing from College Park area
INSERT INTO public.seeds (user_id, spotify_track_id, track_name, artist_name, album_art_url, location, message, created_at) VALUES

-- Very close to College Park (43.6626, -79.3874)
('11111111-1111-1111-1111-111111111111', '3n3Ppam7vgaVa1iaRUc9Lp', 'Mr. Brightside', 'The Killers', 'https://i.scdn.co/image/ab67616d0000b273ccdddd46119a4ff53eaf1f5d', 
 ST_SetSRID(ST_MakePoint(-79.3874, 43.6626), 4326)::geography, 
 'Classic indie rock at College Park! 🎸', NOW() - INTERVAL '2 hours'),

-- Ryerson/TMU Campus (43.6577, -79.3788)
('22222222-2222-2222-2222-222222222222', '0VjIjW4GlUZAMYd2vXMi3b', 'Blinding Lights', 'The Weeknd', 'https://i.scdn.co/image/ab67616d0000b2738863bc11d2aa12b54f5aeb36',
 ST_SetSRID(ST_MakePoint(-79.3788, 43.6577), 4326)::geography,
 'Toronto vibes at TMU 🌃', NOW() - INTERVAL '1 day'),

-- Eaton Centre (43.6544, -79.3807)
('11111111-1111-1111-1111-111111111111', '7qiZfU4dY1lWllzX7mPBI3', 'Shape of You', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b273ba5db46f4b838ef6027e6f96',
 ST_SetSRID(ST_MakePoint(-79.3807, 43.6544), 4326)::geography,
 'Shopping soundtrack 🛍️', NOW() - INTERVAL '3 hours'),

-- Nathan Phillips Square (43.6529, -79.3849)
('33333333-3333-3333-3333-333333333333', '09CtPGIpYB4BrO8qb1RGsF', 'As It Was', 'Harry Styles', 'https://i.scdn.co/image/ab67616d0000b2732e8ed79e177ff6011076f5f0',
 ST_SetSRID(ST_MakePoint(-79.3849, 43.6529), 4326)::geography,
 'City Hall vibes 🏛️', NOW() - INTERVAL '5 hours'),

-- CLUSTER 2: North York (Should NOT appear when testing from downtown)
-- These are ~10km away
('22222222-2222-2222-2222-222222222222', '3WMj8moIAXJhHsyLaqIIHI', 'Levitating', 'Dua Lipa', 'https://i.scdn.co/image/ab67616d0000b273be841ba4bc24340152e3a79a',
 ST_SetSRID(ST_MakePoint(-79.4163, 43.7615), 4326)::geography,
 'North York Center vibes 🌆', NOW() - INTERVAL '1 day'),

-- CLUSTER 3: Scarborough (Should NOT appear - ~15km east)
('33333333-3333-3333-3333-333333333333', '4iV5W9uYEdYUVa79Axb7Rh', 'Shivers', 'Ed Sheeran', 'https://i.scdn.co/image/ab67616d0000b2732cd9318193c9b218e0c03f16',
 ST_SetSRID(ST_MakePoint(-79.2377, 43.7731), 4326)::geography,
 'Scarborough Town Centre 🎵', NOW() - INTERVAL '2 days'),

-- CLUSTER 4: Mississauga (Should NOT appear - ~20km west)
('44444444-4444-4444-4444-444444444444', '1r9xUipOqQbjKAiGBcz4H9', 'Heat Waves', 'Glass Animals', 'https://i.scdn.co/image/ab67616d0000b273608367c8340e3e9a5d8f6da4',
 ST_SetSRID(ST_MakePoint(-79.5937, 43.5890), 4326)::geography,
 'Square One energy 🔥', NOW() - INTERVAL '3 days'),

-- A few more downtown seeds for density
('11111111-1111-1111-1111-111111111111', '2takcwOaAZWiXQijPHIx7B', 'Anti-Hero', 'Taylor Swift', 'https://i.scdn.co/image/ab67616d0000b273bb54dde68cd23e2a268ae0f5',
 ST_SetSRID(ST_MakePoint(-79.3832, 43.6532), 4326)::geography,
 'Walking around downtown 🚶', NOW() - INTERVAL '30 minutes'),

('22222222-2222-2222-2222-222222222222', '5Z01UMMf7V1o0MzF86s6WJ', 'Someone Like You', 'Adele', 'https://i.scdn.co/image/ab67616d0000b2732118bf9b198b05a95ded6300',
 ST_SetSRID(ST_MakePoint(-79.3900, 43.6600), 4326)::geography,
 'Evening walk 🌙', NOW() - INTERVAL '6 hours');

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
