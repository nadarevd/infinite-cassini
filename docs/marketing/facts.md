# Meadow claimable facts

The only product claims any Meadow post, page or pitch may make. Every line has the code or SQL that proves it. If the code changes, this file changes in the same commit, and the code wins over this file.

Last verified: 2026-10-14, against `main` (4f3be34, app 0.3.0) and sheepjet `master` (218254b, migrations up to 036).

Paths starting `Meadow/` and `Web/` are in this repo. Paths starting `sheepjet/` are in `/Users/dnadarevic/personal/sheepjet/services/meadow/`.

Note: `Meadow/docs/FEATURES.md` was last verified on 2026-09-07 and is stale on push notifications, the mystery funnel and full songs. Use this file, not FEATURES.md, for marketing.

## Claimable

| # | Claim (safe wording) | Evidence |
|---|---|---|
| F1 | Meadow is an iPhone app in public beta through TestFlight. It is not on the App Store. | `Meadow/TestFlight/WhatToTest.en-US.txt`, TestFlight link in `docs/marketing/testflight-launch.md` |
| F2 | Needs iOS 26.2 or later. | `Meadow/TestFlight/WhatToTest.en-US.txt` (last line) |
| F3 | You plant a song at the spot where you stand, with an optional note. | `sheepjet/sql/026_unlimited_planting_and_tester_pro.sql` (`plant_seed` takes `lat`, `lon`, `message`) |
| F4 | Within 500 m a seed appears on your map as a mystery (a question mark). | `Meadow/Meadow/Models/Seed.swift` `GameRules.discoveryRadius = 500`; `sheepjet/sql/036_mystery_funnel.sql` |
| F5 | Walk within 50 m and the song reveals itself, for good. Until then the server does not even send the song. | `GameRules.revealRadius = collectRadius` (50) in `Seed.swift`; `Meadow/Meadow/Views/Explore/MysterySeedCard.swift`; `036_mystery_funnel.sql` |
| F6 | Within 50 m you can hear a 30 second preview and collect the seed. | `GameRules.collectRadius = 50`; `Meadow/Meadow/Services/PreviewPlayer.swift`; server check in `collect_seed` (`sheepjet/sql/007_seed_distance.sql`) |
| F7 | You can't browse songs from your couch. You have to walk there. | F4 to F6 together |
| F8 | Rustling grass hints where seeds are hiding further away. | `Meadow/Meadow/Models/RustlePatches.swift`; `sheepjet/sql/034_seed_areas.sql`; WhatToTest |
| F9 | The seed compass points to the nearest seed you haven't collected, at any distance. It never gives an exact spot. | `Meadow/Meadow/Models/NearestSeed.swift`; `sheepjet/sql/035_nearest_seed_anywhere.sql` (rounded distance, eight compass points) |
| F10 | Collecting is free and unlimited. No garden cap. | `Web/app/data/homeFaq.ts`; no collect limit in `collect_seed` |
| F11 | Planting is unlimited during the beta. | `sheepjet/sql/026_unlimited_planting_and_tester_pro.sql` (`meadow_planting_unlimited()` returns true, applied 2026-10-08 per `docs/releases/0.2.0.md` item 4); `GameRules.weeklyPlantingLimitEnabled = false` in `Seed.swift` |
| F12 | Seeds expire, so the map keeps changing. Collected songs stay in your garden after the seed expires. | `sheepjet/sql/009_lockdown.sql` `meadow_seed_lifetime`; `Web/app/data/homeFaq.ts` |
| F13 | Quests and levels. Daily and weekly quests earn XP, you level up to 50 and earn rank badges from Seed to Old Grove. | `Meadow/Meadow/Models/QuestRules.swift` (`cap = 50`); `sheepjet/sql/028_quests.sql`; WhatToTest |
| F14 | Marker skins: your seeds can wear a skin, from Matte and Glossy to Eldertree, Sparkle, Cherry Blossom and Vinyl. Some animate when selected. Circle or rounded square. | `sheepjet/sql/029_marker_skins.sql`, `031_skin_adjustments.sql`; WhatToTest |
| F15 | Push notifications for likes, comments, follows and more. Live and working. | `sheepjet/sql/032_push.sql`; WhatToTest; owner confirmation 2026-10-14 |
| F16 | Auto-collect (optional, with "Always" location) picks up seeds you walk within 50 m of, with the app closed. Uses more battery. | `Meadow/Meadow/Views/SettingsView.swift` (auto-collect copy) |
| F17 | Auto-plant (optional) can plant the Apple Music song you are really listening to as you walk. Turn it on from the tools button on the map. | `Meadow/Meadow/Models/AutoPlantRule.swift`, `Meadow/Meadow/State/AutoPlanter.swift`; WhatToTest |
| F18 | The full song is one tap away: open it in Apple Music, or with an Apple Music subscription send it to the Music app's queue. | `MusicTrack.storeURL` in `Meadow/Meadow/Models/MusicTrack.swift`; `Meadow/Meadow/Services/SystemMusicQueue.swift`; `Web/app/data/homeFaq.ts` |
| F19 | No Apple Music subscription needed. Previews come from Apple's free catalogue. | `Meadow/Meadow/Views/Onboarding/SignupCatalogView.swift` ("Millions of 30-second previews") |
| F20 | It works anywhere with an iPhone, but most seeds are in downtown Toronto (Yonge/Bloor to Union Station). Almost everywhere else the map is empty, so you can be first. | 035 (compass works at any distance); seeding plan in `docs/marketing/testflight-launch.md` |
| F21 | Set your Home by searching an address and dragging the circle. | WhatToTest; `Meadow/Meadow/Models/HomeZoneDraft.swift` |
| F22 | Feed and comments on seeds. The feed names a neighbourhood, never an exact location. | `Meadow/docs/FEATURES.md` (feed section) |
| F23 | Nothing to buy in the beta. No paywall, no subscription. | `Meadow/Meadow/App/BetaMode.swift` (`plusEnabled = false`) |
| F24 | Built by one person in Toronto. | owner |
| F25 | Meadow+ promise, exact wording only: "Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it." Link the terms page when it is published. | Owner decision 2026-10-14; draft terms `docs/marketing/meadow-plus-beta-terms.md`. See O2 below. |

## Forbidden claims

| # | Do not say | Why | Evidence |
|---|---|---|---|
| X1 | Meadow plays full songs, or "listen to the whole track in Meadow" | The app plays 30 second previews. Full songs play in Apple Music, not in Meadow. | `PreviewPlayer.swift`, `SystemMusicQueue.swift` |
| X2 | "within 150 m / 80 m" | Old 0.2.0 radii. Now 500 m mystery, 50 m reveal and collect. | `GameRules` in `Seed.swift` |
| X3 | "10 songs a week" or any planting limit | Unlimited in the beta (026). | F11 |
| X4 | A specific seed lifetime ("7 days", "30 days") | Unresolved, see O1. | `009_lockdown.sql` `meadow_seed_lifetime`, `026` |
| X5 | "On the App Store", App Store badge, "Download on the App Store" | TestFlight beta only. | F1 |
| X6 | "Free forever", "lifetime", "for life" | Use the exact Meadow+ promise (F25). | Owner decision 2026-10-14 |
| X7 | Meadow+ prices, Meadow+ features as available | Meadow+ is off in the app. Pricing page shows planned prices, posts should not. | `BetaMode.swift` |
| X8 | "Lots of songs in [city other than Toronto]" | Map is empty outside downtown Toronto. | F20 |
| X9 | Exact seed locations from the compass, or "find any seed instantly" | Compass is rounded, never exact. | 035 |
| X10 | Android, web app, iPad | iPhone only. | F1 |
| X11 | Playlist import, Sign in with Apple, "My Meadow" playlist export | Need a paid Apple developer membership; status unverified. Ask the owner before claiming. | `Meadow/docs/FEATURES.md` (sections on Apple Music, Sign in with Apple) |
| X12 | User numbers, seed counts, growth figures | Only from a number the owner gives that week, with the date. | none |
| X13 | Apple or Apple Music endorsement, Apple logos | Apple marketing guidelines. Say "Apple Music" in plain text only. | Apple identity guidelines |

## Open items the owner must resolve

- **O1. Seed lifetime.** Every account is Meadow+ on the server until paid launch (026, 038), and `plant_seed` sets `expires_at = now() + meadow_seed_lifetime(is_premium)`, so every beta seed lasts 30 days (owner decision 2026-10-14). The 7 days the app passes (`AppModel.swift` around line 934) is used only by the demo world's mock; real seeds show the server's `expires_at`. After paid launch free accounts are planned at under 7 days, one sheepjet setting (`meadow_free_seed_lifetime()`, 038). The website still says seven days (`Web/app/data/homeFaq.ts`, `Web/app/components/MeadowFooter.vue`, `HomeHowItWorks.vue`, demo copy). Decide the public number, then fix the site and add it to this file.
- **O2. Meadow+ grant window.** Resolved by sheepjet 038 once deployed: the grant has no end date until the owner sets `meadow_paid_launch_date()`. Until 038 is live in production, only claim F25 for people who join before 2026-11-04.
- **O3. Web demo radii.** The interactive demo on plantasong.com still uses 150 m / 80 m behaviour (`Web/app/data/demoWorld.ts`, `DemoMapYou.vue`). That is code, not copy, so it was left alone. Engineer task.
- **O4. plantasong.com/beta.** Does not exist on `main` yet. Until it does, posts use the TestFlight link or "link in bio".
