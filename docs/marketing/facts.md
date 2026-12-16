# Meadow claimable facts

The only product claims any Meadow post, page or pitch may make. Every line has the code or SQL that proves it. If the code changes, this file changes in the same commit, and the code wins over this file.

**Release update, 2026-12-16.** Meadow 1.2.2 has been on the App Store since 2026-12-15 (app id 6819078888, https://apps.apple.com/app/meadow/id6819078888; checked against Apple's public lookup). Meadow+ is on sale, free-tier limits have applied since 2026-11-04 (`sheepjet/sql/050_paid_launch_date.sql`), and Founding has been closed to new accounts since 2026-10-25 (`sheepjet/sql/057_no_new_founders_retire_social_quests.sql`). F1 and X5 are updated below. Rows that say "during the beta", "after paid launch" or "before paid launch" (F11, F12, F23, F25, F28 to F30, X3, X4, X7, X17, X21) describe the time before release and need a full pass before the next campaign: until then, state the free and Meadow+ limits in the present tense and do not offer Meadow+ for joining.

Last verified: 2026-10-16 (Meadow+ tiers, prices and trial added from owner decisions; earlier refresh 2026-10-15 for Buffer batch 1), against `build/0.3.1` (c2c364d, app 0.3.1 in progress; 0.3.0 is the build on TestFlight) and sheepjet `master` (b863c4c, migrations up to 042; owner confirms 037, 038, 040 and 042 are deployed to production).

Paths starting `Meadow/` and `Web/` are in this repo. Paths starting `sheepjet/` are in `/Users/dnadarevic/personal/sheepjet/services/meadow/`.

Note: `Meadow/docs/FEATURES.md` was last verified on 2026-09-07 and is stale on push notifications, the mystery funnel and full songs. Use this file, not FEATURES.md, for marketing.

## Claimable

| # | Claim (safe wording) | Evidence |
|---|---|---|
| F1 | Meadow is an iPhone app on the App Store, free to download, released 2026-12-15 (version 1.2.2). Say "on the App Store"; the official "Download on the App Store" badge may be used unmodified. | Apple lookup for id 6819078888 (2026-12-16); App Store Connect state Ready for Distribution; `Web/app/utils/appStore.ts` |
| F2 | Needs iOS 26.2 or later. | `Meadow/TestFlight/WhatToTest.en-US.txt` (last line) |
| F3 | You plant a song at the spot where you stand, with an optional note. | `sheepjet/sql/026_unlimited_planting_and_tester_pro.sql` (`plant_seed` takes `lat`, `lon`, `message`) |
| F4 | Within 500 m a seed appears on your map as a mystery (a question mark). | `Meadow/Meadow/Models/Seed.swift` `GameRules.discoveryRadius = 500`; `sheepjet/sql/036_mystery_funnel.sql` |
| F5 | Walk within 50 m and the song reveals itself, for good. Until then the server does not even send the song. | `GameRules.revealRadius = collectRadius` (50) in `Seed.swift`; `Meadow/Meadow/Views/Explore/MysterySeedCard.swift`; `036_mystery_funnel.sql`; `sheepjet/sql/040_seed_cards_reveal.sql` (deployed: the feed, profiles and seed lookups also send no song, note or exact spot for a seed you have not revealed, planted or collected) |
| F6 | Within 50 m you can hear a 30 second preview and collect the seed. | `GameRules.collectRadius = 50`; `Meadow/Meadow/Services/PreviewPlayer.swift`; server check in `collect_seed` (`sheepjet/sql/007_seed_distance.sql`) |
| F7 | You can't browse songs from your couch. You have to walk there. | F4 to F6 together |
| F8 | Rustling grass hints where seeds are hiding further away. | `Meadow/Meadow/Models/RustlePatches.swift`; `sheepjet/sql/034_seed_areas.sql`; WhatToTest |
| F9 | The seed compass points to the nearest seed you haven't collected, at any distance. It never gives an exact spot. | `Meadow/Meadow/Models/NearestSeed.swift`; `sheepjet/sql/035_nearest_seed_anywhere.sql` (rounded distance, eight compass points) |
| F10 | Collecting is free and unlimited. No garden cap. | `Web/app/data/homeFaq.ts`; no collect limit in `collect_seed` |
| F11 | Planting is unlimited during the beta. | `sheepjet/sql/042_meadow_plus.sql` (`meadow_planting_unlimited()` = not launched); `sheepjet/sql/026_unlimited_planting_and_tester_pro.sql` (`meadow_planting_unlimited()` returns true, applied 2026-10-08 per `docs/releases/0.2.0.md` item 4); `GameRules.weeklyPlantingLimitEnabled = false` in `Seed.swift` |
| F12 | Seeds expire, so the map keeps changing. During the beta a seed lasts 30 days. Collected songs stay in your garden after the seed expires. | `sheepjet/sql/042_meadow_plus.sql` (`plant_seed`: 30 days for Meadow+, and every beta account is Founding, so Meadow+); `sheepjet/sql/038_meadow_plus_until_launch.sql` (`meadow_plus_seed_lifetime()` = 30 days, every beta account is Meadow+), `plant_seed` (026); owner decision 2026-10-14; `sheepjet/sql/009_lockdown.sql` `meadow_seed_lifetime`; `Web/app/data/homeFaq.ts` |
| F13 | Quests and levels. Daily and weekly quests earn XP, you level up to 50 and earn rank badges from Seed to Old Grove. | `Meadow/Meadow/Models/QuestRules.swift` (`cap = 50`); `sheepjet/sql/028_quests.sql`; WhatToTest |
| F14 | Marker skins: your seeds can wear one of twelve skins, from Matte and Glossy to Eldertree, Sparkle, Cherry Blossom and Vinyl. Some animate when selected. Circle or rounded square. | `Meadow/Meadow/Models/MarkerSkin.swift` (12 skins); `sheepjet/sql/029_marker_skins.sql`, `031_skin_adjustments.sql`; WhatToTest |
| F15 | Push notifications for likes, comments, follows and more. Live and working. | `sheepjet/sql/032_push.sql`; WhatToTest; owner confirmation 2026-10-14 |
| F16 | Auto-collect (optional, with "Always" location) picks up seeds you walk within 50 m of, with the app closed. Uses more battery. | `Meadow/Meadow/Views/SettingsView.swift` (auto-collect copy) |
| F17 | Auto-plant (optional) can plant the Apple Music song you are really listening to as you walk. Turn it on from the tools button on the map. | `Meadow/Meadow/Models/AutoPlantRule.swift`, `Meadow/Meadow/State/AutoPlanter.swift`; WhatToTest |
| F18 | The full song is one tap away: open it in Apple Music, or with an Apple Music subscription send it to the Music app's queue. | `MusicTrack.storeURL` in `Meadow/Meadow/Models/MusicTrack.swift`; `Meadow/Meadow/Services/SystemMusicQueue.swift`; `Web/app/data/homeFaq.ts` |
| F19 | No Apple Music subscription needed. Previews come from Apple's free catalogue. | `Meadow/Meadow/Views/Onboarding/SignupCatalogView.swift` ("Millions of 30-second previews") |
| F20 | It works anywhere with an iPhone, but most seeds are in downtown Toronto (Yonge/Bloor to Union Station). Almost everywhere else the map is empty, so you can be first. | 035 (compass works at any distance); seeding plan in `docs/marketing/testflight-launch.md` |
| F21 | Set your Home by searching an address and dragging the circle. | WhatToTest; `Meadow/Meadow/Models/HomeZoneDraft.swift` |
| F22 | Feed and comments on seeds. The feed names a neighbourhood, never an exact location. | `Meadow/docs/FEATURES.md` (feed section) |
| F23 | Nothing to buy in the beta. No paywall, no subscription. | `Meadow/Meadow/App/BetaMode.swift` (`paidLaunch = false`); server `meadow_paid_launch_date()` null |
| F24 | Built by one person in Toronto. | owner |
| F25 | Meadow+ promise, exact wording only: "Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it." Link the terms page when it is published. Meadow+ features are not switched on in the app yet, so never describe what it includes. | Owner decision 2026-10-14; `sheepjet/sql/038_meadow_plus_until_launch.sql` (grant open until `meadow_paid_launch_date()` is set, null today; deployed per owner 2026-10-15); `sheepjet/sql/042_meadow_plus.sql` (Founding status, deployed 2026-10-15); `Web/app/pages/beta.vue`; draft terms `docs/marketing/meadow-plus-beta-terms.md`. |
| F26 | Invite friends: in 0.3.1 every account gets a personal 8-character invite code and a link to plantasong.com/beta (which now redirects to plantasong.com/download), from Settings > Invite friends. A new member enters the code at sign-up (or within their first 30 days). No self-referral. There is no reward for inviting yet. Claim only once 0.3.1 is on TestFlight. | `Meadow/Meadow/Views/Settings/InviteSheet.swift`, `InviteFriendsRow.swift`, `Models/SignupAttribution.swift`; `sheepjet/sql/037_growth_attribution.sql` (`my_referral_code`, `redeem_referral_code`, MWG04 30-day window); `docs/releases/0.3.1.md` item 9 |
| F27 | Sign-up asks an optional "How did you hear about Meadow?" (TikTok, Instagram, X, LinkedIn, Reddit, Product Hunt, a friend, saw a seed, other). Claim only once 0.3.1 is on TestFlight. Useful as an ask ("if you join, tell it you came from TikTok"). | `Meadow/Meadow/Models/SignupAttribution.swift`, `Views/Onboarding/SignupHeardView.swift`; 037 `signup_sources` |
| F28 | Founding members. Every account created during the beta (before paid launch) is a Founding member, with a member number in the order people joined. Numbers are never reused. Pair it only with the F25 wording. Don't say the app shows the number or a badge yet: 0.3.0 has no Founding UI. Don't state a cap or a closing member number (21 is only today's account count); how Founding is assigned after paid launch is pending an owner decision. | `sheepjet/sql/042_meadow_plus.sql` (`meadow_plus_members.founding_number`, backfill of every profile, new accounts Founding while the window is open; deployed per owner 2026-10-15); `git grep -i founding v0.3.0 -- Meadow/Meadow` finds nothing |
| F29 | After paid launch, seeds from a free account last 5 days; Meadow+ seeds last 30 days. Collected songs stay either way. Say "after paid launch". | Owner decision; `Meadow/docs/PRICING.md`; plantasong.com landing, FAQ and /pricing (docs/0.3.1-plus-refresh) |
| F30 | After paid launch the free tier keeps unlimited collecting, garden, search, social, quests, notifications and Day/Week stats, and can plant 3 a day within 10 a week. Meadow+ adds unlimited planting, 30-day seeds, background auto-plant, Month/6M/Year stats, Apple Music playlist export, "Part of Meadow+" marker skins and a + badge. Founding members already have export, the longer stats and those skins in the beta. Only once the website with these numbers is deployed. | `Meadow/docs/PRICING.md`; `Web/app/pages/pricing.vue` |

## Forbidden claims

| # | Do not say | Why | Evidence |
|---|---|---|---|
| X1 | Meadow plays full songs, or "listen to the whole track in Meadow" | The app plays 30 second previews. Full songs play in Apple Music, not in Meadow. | `PreviewPlayer.swift`, `SystemMusicQueue.swift` |
| X2 | "within 150 m / 80 m" | Old 0.2.0 radii. Now 500 m mystery, 50 m reveal and collect. | `GameRules` in `Seed.swift` |
| X3 | "10 songs a week" or any planting limit | Unlimited in the beta (026). | F11 |
| X4 | "7 days" or any seed lifetime other than 30 days in the beta / with Meadow+, and 5 days for free accounts after paid launch | Beta seeds last 30 days (F12); free seeds after launch last 5 days (F29). | 038, owner decision |
| X5 | "Beta", "TestFlight", "coming soon" or "join before paid launch" as the way to get Meadow | Meadow is on the App Store (F1). TestFlight is only for testers of upcoming builds. | F1 |
| X6 | "Free forever", "lifetime", "for life" | Use the exact Meadow+ promise (F25). | Owner decision 2026-10-14 |
| X7 | Meadow+ prices or the trial in posts, Meadow+ as something you can buy today | Nothing is sold until paid launch. Prices ($4.99 a month; $35.99 a year, Save 40%, with a 1-week free trial) appear on /pricing and in the paid-launch notice (`docs/marketing/paid-launch-notice.md`) only; posts wait for the paid-launch announcement. | `BetaMode.swift` (`paidLaunch = false`); `Meadow/docs/PRICING.md` |
| X8 | "Lots of songs in [city other than Toronto]" | Map is empty outside downtown Toronto. | F20 |
| X9 | Exact seed locations from the compass, or "find any seed instantly" | Compass is rounded, never exact. | 035 |
| X10 | Android, web app, iPad | iPhone only. | F1 |
| X11 | Playlist import, Sign in with Apple, "My Meadow" playlist export | Need a paid Apple developer membership; status unverified. Ask the owner before claiming. | `Meadow/docs/FEATURES.md` (sections on Apple Music, Sign in with Apple) |
| X12 | User numbers, seed counts, growth figures | Only from a number the owner gives that week, with the date. | none |
| X13 | Apple or Apple Music endorsement, Apple logos | Apple marketing guidelines. Say "Apple Music" in plain text only. | Apple identity guidelines |
| X14 | The new onboarding (globe, Music Garden tour, falling seed) as available | In development on build/0.3.1 branches, not in any TestFlight build. | `git log` onboarding-v3 merges, developer flag |
| X15 | Rewards for inviting friends, "invite and earn", referral perks | Referrals are recorded only; no reward exists (037 leaves a future `referral_rewards` table). | 037 header |
| X16 | Invite codes, Invite friends or the sign-up question as available, before 0.3.1 is on TestFlight | 0.3.1 is not released yet. | `docs/releases/0.3.1.md` (Status: open) |
| X17 | "Join before <date>" framed as a deadline or urgency | There is no public paid-launch date (F1), and the promise is stated only with the F25 wording, never as a countdown. | 050 |
| X18 | Founding number or Founding/Meadow+ badge visible in the app, sky paywalls, a Meadow+ screen | Server-side only (042). The paywalls and badge UI are on build/0.3.1 or later branches, not on TestFlight. | `git log` build/0.3.1-paywall-v2; v0.3.0 has no Founding code |
| X19 | Free-tier numbers beyond F29/F30 (auto-plant caps), any 3-day trial, a trial on monthly, a $0.99 first month, $3.99 monthly, $24.99 or $29.99 yearly | Monthly has no intro offer; the $0.99 month was not adopted; yearly is $35.99. | `Meadow/docs/PRICING.md` (owner decision 2026-10-16) |
| X20 | Season skins, or skins beyond the twelve in F14 | Season skins do not exist. "Part of Meadow+" marker skins are owned only by Founding and Meadow+ members (F30). | `MarkerSkin.swift`; owner 2026-10-16 |
| X21 | Buying Meadow+ in TestFlight | Sandbox and TestFlight purchases will not grant Meadow+ until public release. | sheepjet `fix/meadow-plus-guards` |

## Open items the owner must resolve

- **O1. Seed lifetime on the website.** Fixed on branch `docs/0.3.1-plus-refresh` (landing, FAQ, footer, demo, /pricing, privacy now say 5 days free / 30 days Meadow+). Not deployed until the owner merges it.
- **O2. Meadow+ grant window.** Resolved: 038 is deployed (owner, 2026-10-15), no end date until `meadow_paid_launch_date()` is set. The terms page (`docs/marketing/meadow-plus-beta-terms.md`) is still a draft; publish it so posts can link it.
- **O3. Web demo radii.** Resolved in the repo: `Web/app/data/demoWorld.ts` uses 500 m / 50 m / 50 m (checked 2026-10-16).
- **O4. plantasong.com/beta.** Built and merged on `build/0.3.1` (3ad5494) but still not on `main` as of 2026-10-15 (`Web/app/pages/beta.vue` absent there), so not deployed as far as the repo shows. Until the owner deploys it (and checks the log_beta_visit 204 per `docs/releases/0.3.1.md`), posts use the TestFlight link or "link in bio", and keep the UTM link in frontmatter. Invite links from 0.3.1 also point at /beta, so deploy it before 0.3.1 ships.
- **O5. 0.3.1 on TestFlight.** F26 and F27 unlock the day 0.3.1 is the public TestFlight build. Update F1 and this line then.
