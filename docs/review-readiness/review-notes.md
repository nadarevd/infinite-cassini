# App Review notes for Meadow 0.3.2

Drafted 19 October 2026 on `build/0.3.2-review-submission`, against the app at
`build/0.3.1` (MARKETING_VERSION 0.3.1, to be bumped to 0.3.2) and sheepjet
`services/meadow` migrations up to 044. Nothing here has been pasted into App
Store Connect. The owner pastes it.

Guideline 2.3.1(a) says new features must be described "with specificity" and
generic notes are rejected. So the paste block below names every feature, the
exact path to it, and what the reviewer should expect to see. Section B is the
background for the owner and is not pasted.

Placeholders to fill before pasting:

| Marker | Who fills it | Where it comes from |
|---|---|---|
| `[DEMO EMAIL]`, `[DEMO PASSWORD]` | Owner | `docs/review-readiness/demo-account.md` |
| ~~`[LANE A: SERVER SWITCHES]`~~ filled | Lane A | Disclosure of every server-driven switch (expected: `meadow_paid_launch_date()`, the sandbox purchase allowlist, `latest_app_version()`, Invite friends needing server 037, the Membership section reading `my_plus()`) |
| ~~`[LANE E: MODERATION]`~~ filled | Lane E | UGC moderation summary (report, block, mute, filter, response time, ban) |
| `[VIDEO LINK]` | Owner | The screen recording (see demo-account.md, section 6) |
| `PURCHASES` variant | Owner | Keep **variant 2** (decided: the review build is the paid-launch build, see SHIPPING.md section 4). Variant 1 only applies if the build ships with `BetaMode.paidLaunch = false`; keep **variant 2** if it ships with `paidLaunch = true` and the two products are attached to the version |

Check the final paste with `wc -c`: the Notes field holds 4000 characters.
With placeholders the block is about 3,350 characters (variant 2) or 3,000
(variant 1), so Lane A and Lane E share roughly 650 characters. Lane C asked for the "Why an account is required" section (19 Oct). If Lane A or Lane E run long, move the detail into
an attachment (App Review Information allows a file) and keep one line each in
the notes.

---

## A. Paste block (App Review Information → Notes)

```
Thank you for reviewing Meadow. Meadow lets people leave a song (a 30-second Apple preview) at a real place, and lets others find it by walking there.

DEMO ACCOUNT
Email: [DEMO EMAIL]
Password: [DEMO PASSWORD]
Verified and ready. A screen recording of the app on a real walk: [VIDEO LINK]

SEEING IT WORK FROM ANYWHERE
Content depends on where you are. We planted real seeds at Apple Park (around 37.3349,-122.0090 and the Visitor Center), Infinite Loop, Main Street Cupertino and Memorial Park. Elsewhere:
1. Profile tab > gear icon > Help > "How Meadow works" plays an interactive tour of plant, discover and collect with sample content and no location.
2. The compass button on the Explore map points to the nearest seed at any distance.
3. The video above shows discovery and collection on a real walk.

FEATURES AND WHERE TO FIND THEM
- Explore map (tab 1): seeds within 500 m show as a question mark. Within 50 m the song, note and planter are revealed and Collect works. Rustling grass marks areas with seeds further away.
- Plant: round + button on Explore > search a song > optional note (140 chars) > Plant. Plants at your current spot; needs Precise Location.
- Collect: tap a revealed seed > Collect, or Settings > Auto-collect, which uses "Always" location to collect seeds you walk past with the app closed.
- Auto-plant: tools button on the Explore map. Plants the Apple Music song you are playing as you walk. Off by default.
- Garden (tab 2): collected and planted songs, search, sort, filter. Open any song in Apple Music.
- Meadow feed (tab 3): posts, photos, likes, comments, follows. Shows a neighbourhood, never coordinates.
- Profile (tab 4): page, stats (Profile > Your Stats), quests and levels (trophy button on Explore), marker skins, notifications, Set Home, Invite friends (Settings).
- Meadow+ (Settings > Membership): see PURCHASES.

SERVER-DRIVEN BEHAVIOUR
Server-side settings, disclosed: a paid-launch date sets free-tier limits, and accounts created before it keep Meadow+ at no cost. Sandbox purchases count only for allowlisted accounts, including this demo account. Membership and Invite friends appear when the server supports them. TestFlight builds alone may suggest an update.

WHY AN ACCOUNT IS REQUIRED
Planting, collecting, the garden, profiles, likes, comments and follows all belong to an account. Before signing in, a person sees a short preview tour. Sign-in is Sign in with Apple or email and password. There are no review prompts in the app.

LOCATION
"While Using" powers the map, planting and collecting. "Always" is optional and only used for auto-collect, which can be turned off in Settings. Other users never see coordinates.

USER-GENERATED CONTENT (1.2)
Every seed, post, reply, comment and profile has a "..." menu to Report (9 reasons), Mute or Block. Blocking is mutual and hides all of that person's content. Slurs are filtered before text is posted. Reports reach our team within 15 minutes and are resolved within 24 hours.

ACCOUNT DELETION
Profile > gear icon (Settings) > Account > Delete account. The server deletes the account, its content and photos, and revokes the Sign in with Apple token.

MUSIC (5.2.1)
Previews and artwork come from Apple's iTunes Search API and are played in the app with a link to the full song in Apple Music. Meadow hosts no audio. MusicKit is optional (playlist export, the Music app queue, auto-plant) and needs the user's own Apple Music subscription.

PURCHASES
[VARIANT 1] None in this build. Every feature is free and nothing can be bought.
[VARIANT 2] Meadow+ auto-renewing subscription: com.dnadarevic.meadow.plus.monthly ($4.99/month, no trial) and com.dnadarevic.meadow.plus.yearly ($35.99/year, 1-week free trial). The demo account is a free account. To test: Settings > Membership > Meadow+ opens the paywall. Sandbox purchases are enabled for the demo account. Restore Purchases is on the Meadow+ screen. Terms and privacy links are on the paywall and in Settings > Legal.
```

Delete the unused `[VARIANT n]` line and its tag before pasting.

---

## B. Background for the owner (not pasted)

### Feature list, with the evidence each line rests on

| Feature | How a reviewer reaches it | Evidence |
|---|---|---|
| Mystery at 500 m, reveal and collect at 50 m | Explore tab | `GameRules` in `Meadow/Meadow/Models/Seed.swift`; sheepjet 036, 040 |
| Rustling grass | Explore map, zoomed out | `Models/RustlePatches.swift`; sheepjet 034 |
| Seed compass | Explore map compass button | `Views/Explore/SeedCompassButton.swift`; sheepjet 035 |
| Plant | Explore, round + | `Views/Explore/DropSeedSheet.swift`; `plant_seed` |
| Auto-collect | Settings | `Views/SettingsView.swift` (auto-collect copy) |
| Auto-plant | Explore tools button | `Models/AutoPlantRule.swift`, `State/AutoPlanter.swift` |
| Garden | Garden tab | `Views/Garden/GardenView.swift` |
| Feed, posts, comments | Meadow tab | `Views/Feed/` |
| Quests, levels to 50 | Explore trophy button | `Models/QuestRules.swift`; sheepjet 028 |
| Marker skins (12) | Profile | `Models/MarkerSkin.swift`; sheepjet 029, 031, 043 |
| Push notifications | Notifications inbox | sheepjet 032 |
| Set Home | Profile / Settings | `Models/HomeZoneDraft.swift` |
| Invite friends | Settings | `Views/Settings/InviteSheet.swift`; sheepjet 037 (row hidden without it) |
| Tour | Settings > Help > How Meadow works | `Views/SettingsView.swift` line ~358 |
| Meadow+ settings, Founding number | Settings > Membership | `Views/Plus/PlusSettingsView.swift`; sheepjet 042 |
| Paywall | Only when `BetaMode.paidLaunch` is true | `Meadow/Meadow/App/BetaMode.swift` |
| Music provider picker | Settings > Music provider | `Views/SettingsView.swift` |

Before pasting, the owner (or Lane A) confirms each path on the exact build
that is uploaded. The paths above were read from code, not tapped through.

### Things in the build a reviewer can hit that the notes do not cover

These are rejection risks found while writing the notes. They are in app code,
which this lane does not own, so they are listed here and in
`metadata-audit.md` for the lanes that do.

1. **"Read the promise" opens a 404.** `MeadowPlusContract.promiseURL` is
   `https://www.plantasong.com/meadow-plus-beta`, which returns 404 today
   (checked 19 Oct 2026). Guideline 2.1 asks for working URLs. This branch adds
   a site redirect from `/meadow-plus-beta` to `/terms#meadow-plus` (section
   "Meadow+ and early testers", which carries the promise); it works once the
   Web change is deployed. The owner may instead publish
   `docs/marketing/meadow-plus-beta-terms.md` as its own page.
2. **The word "beta" in the app.** `Views/Plus/PlusSettingsView.swift` footer:
   "You joined during the beta, so you keep Meadow+ for as long as Meadow
   offers it." Guideline 2.2. Suggested replacement: "You joined before paid
   launch, so you keep Meadow+ for as long as Meadow offers it."
3. **"A newer Meadow is ready in TestFlight."** `AppModel+Activation.swift`
   shows this toast, with a button that opens `itms-beta://`, whenever the
   server's `latest_app_version()` is newer than the running build. An App
   Store build must not point at TestFlight (Guideline 2.2). Either guard it
   out of App Store builds (check the receipt environment) or never set
   `latest_version` above the version in review. This is a server-driven
   switch and belongs in Lane A's disclosure.
4. **Founding demo account cannot reach the paywall.** Every account created
   while `meadow_paid_launch_date()` is null becomes Founding with Meadow+. A
   reviewer on such an account never sees the purchase flow. For variant 2,
   `demo-account.md` section 4 turns the demo account back to free.
5. **Video in posts.** WHAT-MEADOW-DOES section 14 says a picked video is
   stored as its first frame and never plays. If the composer still offers
   videos, a reviewer may read it as broken (2.1). Hide video from the picker
   or confirm it plays.
6. **Quest rewards.** WHAT-MEADOW-DOES section 14 says quests name a reward
   nobody grants. sheepjet 030 (`quest_skin_rewards`) may have fixed this.
   Confirm on the build; if a named reward is not granted, it is a 2.3.1
   accuracy problem.
7. **Replies list on profile always empty.** Same source. Minor, but a
   reviewer may see an empty tab.

### Why the music section reads the way it does

- Previews and artwork come from the iTunes Search API
  (`provider = 'previewCatalog'` on seeds; `Views/Onboarding/SignupCatalogView.swift`).
  Apple's terms for the Search API allow previews and artwork to be shown when
  they promote the content, with a link to the store. Every seed has
  "Open in Apple Music" (`MusicTrack.storeURL`), which is that link.
- Meadow does not download, cache for offline, or rebroadcast audio. Previews
  stop when the app leaves the foreground (WHAT-MEADOW-DOES section 13).
- Users choose the songs. Meadow does not program or curate a catalogue.

### Location testing guidance for the owner

- Discovery radius 500 m, reveal and collect 50 m, GPS accuracy must be 50 m
  or better to plant or collect.
- A reviewer in a building at Apple Park may have poor GPS. That is why the
  Apple Park cluster in `demo-account.md` has seeds spread around the ring,
  not one point, and why the tour and the video are listed first for anyone
  away from the seeds.
- Never offer a reviewer a "teleport" or location override in a Release
  build. `FeatureFlags.simulateWalk` is Debug only, which is correct.
