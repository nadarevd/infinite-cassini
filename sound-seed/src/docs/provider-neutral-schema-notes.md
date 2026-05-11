# Provider-Neutral Schema Notes

## Current Spotify Legacy Fields (from supplied public schema dump)

The schema still contains Spotify-specific fields that block full provider neutrality:

- `public.seeds.spotify_track_id` (`text`, NOT NULL)
- `public.user_profiles.spotify_connected` (`boolean`, NOT NULL, default `false`)
- check constraints tied to those columns:
  - `2200_18584_3_not_null` on `seeds.spotify_track_id`
  - `2200_58152_7_not_null` on `user_profiles.spotify_connected`

## Target Direction

The app already uses provider-neutral track data (`provider`, `providerTrackId`) in the client.
The database should match this by using:

- `public.seeds.provider_id` (`text`, NOT NULL)
- `public.seeds.provider_track_id` (`text`, NOT NULL)

`spotify_track_id` should be removed after backfill.
`spotify_connected` should be removed.

## Migration Strategy

Use [src/docs/provider-neutral-schema-migration.sql](src/docs/provider-neutral-schema-migration.sql):

1. Add provider-neutral columns to `seeds`.
2. Backfill from `spotify_track_id`.
3. Enforce NOT NULL and provider format checks.
4. Replace `nearby_seeds` function to return provider-neutral fields.
5. Drop Spotify-specific columns from `seeds` and `user_profiles`.

## App Alignment

- `src/stores/seeds.ts` now inserts:
  - `provider_id`
  - `provider_track_id`

This keeps inserts valid once the migration is applied.

## Notes

- The migration uses `IF EXISTS` / `IF NOT EXISTS` patterns where possible.
- It is designed for your current schema shape from the dump and avoids destructive table rewrites.
- If your production DB has extra function dependencies on `spotify_track_id`, run the migration in staging first and inspect dependency errors before production rollout.

## Signup Repair

- If email signup fails with `Database error saving new user`, the hosted project likely still has a stale `auth.users` trigger from the pre-migration schema.
- Run [sound-seed/supabase_onboarding_setup.sql](sound-seed/supabase_onboarding_setup.sql) in the Supabase SQL Editor to recreate the current onboarding tables and replace the auth signup trigger with a schema-safe version.
