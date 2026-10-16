# Meadow 🌱

Native iOS rebuild of **sound-seed** — location-based music discovery. Walk your
city, find song *seeds* planted by real people, collect them, plant your own.
Pokémon Go, but for music.

Built with **SwiftUI + Liquid Glass (iOS 26)**, **MapKit**, **Swift Charts**,
and zero third-party dependencies.

---

## Run it on your phone (free Apple ID, no paid account needed)

1. **Requirements:** Xcode 26+ on macOS, iPhone running iOS 26+.
2. Open `Meadow.xcodeproj` in Xcode.
3. Select the *Meadow* target → **Signing & Capabilities** → choose your
   **Personal Team** (add your Apple ID under Xcode → Settings → Accounts if
   needed). If the bundle ID collides, change `com.dnadarevic.Meadow` to
   anything unique.
4. Plug in your iPhone, pick it as the run destination, hit **Run**.
5. First launch on device: Settings → General → VPN & Device Management →
   trust your developer certificate.

> Free-account builds expire after 7 days — just hit Run again to re-install.

No keys, no accounts, no backend needed: the app boots into a local **demo
world** that plants ~12 seeds (with real artwork and playable 30s previews)
around your first GPS fix — wherever you are, not just Toronto.

**Testing without walking:** Explore map → leaf button → *Simulate walk*
(Debug builds only). The blue dot wanders at jogging speed; discovery,
auto-collect, quests and the odometer all react as if you were outside.

---

## What's implemented

- **Explore map** — MapKit, custom seed markers (album art, growth stages:
  sprout → bloom → tree), 500m discovery radius (mystery markers), song reveal and
  auto-collect within 50m, pulsing user dot, genre filter, camera follow w/ manual-pan detection.
- **Plant flow** — song search (debounced), 30s preview playback, message,
  drop limit after paid launch (free: 3 a day within 10 a week, Monday UTC reset; Meadow+ unlimited; curator accounts can have their own, server-side), 5-day expiry free / 30-day Meadow+. During the beta every account is a Founding member with Meadow+ and limits are off.
- **Seed detail** — preview player, like, comments, planter profile, distance,
  expiry countdown, collect button with range validation.
- **Garden** — planted/collected toggle, map + list, export to Apple Music
  playlist (dormant until MusicKit is enabled — see below).
- **Public profiles** — banner/avatar/handle/bio, follow, recent seeds;
  cosmetics system (banner gradients + marker skins; "Part of Meadow+" skins owned by Founding and Meadow+ members).
- **Quests** — weekly board (collect, plant, walk-distance, genres, likes)
  with real progress tracking, Monday resets.
- **Stats** — planted/collected/pickups/likes, artists & genres discovered,
  km wandered (GPS odometer), 7-day activity chart, most popular seed.
- **Meadow+** — paywall with mocked entitlement so every premium path is
  testable end-to-end. StoreKit comes later; validate perks/pricing first.
- **Notifications** — local pipeline (seed pickups, milestones, quest
  completion). In mock mode a community simulator occasionally interacts with
  your seeds so you can experience it.
- **Liquid Glass everywhere it belongs** — morphing control cluster
  (`GlassEffectContainer` + `glassEffectID`), glass buttons, glass toasts,
  tab bar minimize-on-scroll, now-playing bottom accessory.

## Architecture — provider & backend agnostic

```
MusicTrack / Seed / UserProfile      standardized payloads (provider + providerTrackID)
        │
MusicCatalog (protocol)              MeadowBackend (protocol)
 ├─ ITunesCatalog        ✅ active    ├─ MockBackend      ✅ active (JSON persistence)
 ├─ AppleMusicCatalog    💤 dormant   └─ SupabaseBackend  💤 dormant (PostgREST, no SDK)
 └─ Spotify / YT Music   🗺 planned
```

Switching providers or backends changes **one adapter**, nothing else. The UI
only ever sees the protocols.

### Music: why the free catalog?

Spotify's API lockdown killed the old approach. Meadow defaults to the
**iTunes Search API** — no key, no OAuth, real Apple Music artwork + 30s
previews. When you join the Apple Developer Program ($99/yr):

1. developer.apple.com → Certificates → Identifiers → your bundle ID →
   enable **MusicKit** app service.
2. In-app Settings → Music provider → **Apple Music**.

`AppleMusicCatalog` (search) and `AppleMusicPlaylistExporter` (playlist
auto-import) are fully written and switch on with zero code changes. Bonus:
iTunes track IDs *are* Apple Music catalog IDs, so seeds collected via the
free catalog export to playlists too.

### Backend: going live with Supabase

1. Run `supabase/migration.sql` in your Supabase SQL editor (extends the
   sound-seed schema: provider-agnostic seed columns, profiles, likes,
   comments, follows, `nearby_seeds_v2` RPC, generated lat/lng columns).
2. Fill in `SupabaseConfig` at the top of `Services/SupabaseBackend.swift`.
3. Settings → Backend → **Use Supabase** → restart.

⚠️ The migration ships **DEV-ONLY permissive RLS policies** (the app has no
auth yet — Sign in with Apple is the planned replacement for Spotify OAuth).
Lock them down before anything public.

## Project layout

```
Meadow/
├── App/          MeadowApp, RootView (tabs, toasts, onboarding gate)
├── Models/       Seed, MusicTrack, UserProfile, Quest, GameRules
├── Services/     catalogs, backends, location (+walk simulator), preview
│                 player, notifications
├── State/        AppModel (the brain), ToastCenter
├── Design/       Theme tokens, shared components
└── Views/        Explore / Garden / Profile / Stats / Quests / Paywall /
                  Settings / Welcome
supabase/migration.sql
```

## Tuning knobs

All gameplay constants live in `Models/Seed.swift → GameRules`:
discovery radius, collect radius, refetch distance, weekly drop limit,
seed lifetimes.

## Known limitations / next steps

- No real auth (device-local identity in mock mode; anon role for Supabase).
- StoreKit, push notifications (APNs), background location: need the paid
  developer program → all stubbed with clean seams.
- Cosmetics storefront is a stub (cosmetics themselves work).
- Seed clustering at far zoom not yet implemented (fine at play-scale zoom).
