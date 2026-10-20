# Meadow — complete feature inventory

Everything the iOS app does today, as built. This is the reference document:
if a feature is not in here, it does not exist yet.

**Last verified:** 7 September 2026, against `Meadow/Meadow/` on `main`.
Radii, planting limits, seed lifetimes, the premium gates (§10) and the
subscription products (§22) were re-checked on **16 October 2026** against
`build/0.3.1`. Other sections may be older than that.

> **Beta status (16 October 2026).** Paid launch is off (`BetaMode.paidLaunch`
> false, server `meadow_paid_launch_date()` null). Every account created before
> paid launch is a Founding member with Meadow+, limits are off and nothing is
> sold. Paid launch is planned for around 31 October 2026. How Founding is
> assigned after that is pending an owner decision. The free-tier numbers below
> are what applies **after** paid launch.

Conventions used below:

- **Constant values** are quoted from source with their file. If a number here
  disagrees with the code, the code is right and this document is stale.
- 🟢 **shipped** — works end to end today.
- 🟡 **partial** — built but degraded, gated on something external, or
  incomplete in a way a user would notice.
- 🔴 **inert** — the UI exists and is reachable, but nothing happens.
- 🔧 **dev only** — behind `#if DEBUG`, not in a release build.

---

## 0. The core loop

The whole product in five sentences:

1. Songs ("seeds") are planted at real GPS coordinates by real people.
2. You can only see them when you are within **500 m**, and only see which
   song they are within **50 m**.
3. You can collect them within that same **50 m** ring.
4. Collected songs go to your **garden**, which is permanent.
5. Free accounts can plant **3 a day within 10 a week**, and each planted song
   lives **5 days** (30 days with Meadow+) before it disappears.

Everything else in this document supports those five sentences.

---

## 1. Gameplay constants

All from `Meadow/Meadow/Models/Seed.swift` → `enum GameRules`.

| Rule | Value | Free / paid |
|---|---|---|
| Discovery radius — seeds appear as mystery markers | **500 m** | same for everyone |
| Reveal radius — the song becomes visible | **50 m** (`= collectRadius`) | same for everyone |
| Collect radius — seeds become collectable | **50 m** | same for everyone |
| Refetch distance — walking this far reloads nearby seeds | **150 m** | same for everyone |
| Planting allowance | **3 a day within 10 a week** | free only, after paid launch; Meadow+ unlimited |
| Auto-plant | foreground only, counts toward the 10, max 3 a week | free; Meadow+ adds background auto-plant, up to 20 a day |
| Seed lifetime | **5 days** free / **30 days** Meadow+ | the gate |
| Allowance reset | **Monday 00:00 UTC** | server, `meadow_weekly_drop_limit()` |

**Growth stages** are driven by how many people have picked a seed up
(`Seed.swift`):

| Stage | Pickups | Marker size | Ring colour |
|---|---|---|---|
| Sprout | 0–2 | 40 pt | accent green |
| Bloom | 3–9 | 46 pt | orange |
| Tree | 10+ | 52 pt | gold |

Collected seeds turn green with a checkmark badge regardless of stage.

---

## 2. Planting 🟢

**Entry** — a detached tab-bar button (`Tab(role: .search)`), present only on
Explore and the Meadow feed. On Explore it plants; on the feed it composes a
post.

**The allowance is checked before the song picker opens**, not after, so nobody
chooses a track and then gets blocked.

**Step 1 — song search** (`SongSearchSheet`, in `Views/Explore/SongSearch/`)
- The header names where the seed will land (the finest place you are in).
- Searches the active catalog provider; minimum **2 characters**, **350 ms**
  debounce, **20** results. Skeleton rows show from the first keystroke.
- Results are re-sorted by your genre priorities from Settings (stable, so
  catalog relevance is kept within a genre). The best match is promoted as a
  top result card; the rest follow as rows.
- Before anything is typed: a **Popular songs** shelf (up to **12**, the
  storefront chart) on every catalog, plus **Recently listened to** (up to
  **12**) on Apple Music. Never your own garden: a song you already have is
  the one the sheet should not nudge you to plant again.
- Tapping a row or cover chooses the song; the round preview button only
  plays it. No results and catalog errors each have their own message, the
  latter with a retry.

**Step 2 — confirm** (`DropSeedSheet`)
- Optional note, hard cap **140 characters**, live counter.
- Shows the remaining allowance ("3 of 10 weekly drops remaining"), or
  "Meadow+ · unlimited drops".
- A 240 pt cover with play/pause on it, so the song can be heard again
  before it is planted.
- **Out of seeds** (`OutOfSeedsView`): once the week's allowance is spent the
  step shows no note or plant button. The chosen song floats over a meadow
  whose sprouts are the allowance, all planted (`MeadowSceneView`), with
  "New ones arrive every Monday." When a tier is on sale the upgrade is
  offered there instead.

**Blockers**: no GPS fix yet; weekly allowance exhausted (routes to the paywall
rather than a dead button).

**On success**: appears on your map immediately, goes to the top of your
garden's Planted tab, toast, quest progress refreshed, and the seed is stamped
with the place chain it was planted in.

**Known asymmetry** 🟡 — the mock backend adds ±5 m of jitter so stacked plants
don't overlap exactly. The PostgREST backend does not.

---

## 3. Collecting 🟢

**Automatic** — on by default (Settings → "Auto-collect"). Every location fix,
anything within **50 m** that you don't already own and haven't collected is
picked up. Walking through a cluster collects all of them.

**Manual** — from the seed sheet, distance-validated. Beyond 50 m the button
reads "Too far away" and a toast says *"<distance> away — get within 50m to collect."*

**Outcomes**: `collected`, `alreadyCollected`, `tooFar`, `ownSeed`, `expired`.

🟢 **The 50 m rule is enforced on the server** by `collect_seed` in
`005_seed_distance.sql`, which also refuses expired and own seeds (see
`docs/sql/README.md`). Until old builds are gone, direct inserts into
`collections` still bypass it. Any collect error is also reported to the user as
"too far", which is misleading.

---

## 4. The map 🟢

`Views/Explore/ExploreMapView.swift`

- SwiftUI `Map`, all four gestures (pan, zoom, rotate, pitch), **3D realistic
  elevation in every look**, all Apple map controls hidden in favour of custom
  glass ones.
- **Follow mode** re-centres on you as you walk, preserving your zoom, heading
  and tilt; it breaks automatically once you pan more than **40 m** away.
- **Discovery ring** — a translucent circle around you, so the rule is
  visible rather than explained.
- **User dot** — blue dot with a pulsing halo.
- **Locate button** — recentres, resumes following. (Resets zoom to 900 m,
  which is arguably wrong.)
- **2D / 3D toggle** — flattens to 0° or tilts to 60°.

### Map looks 🟢

Four, in Settings and the map's own picker. Points of interest and traffic are
**off in all four** so seeds are the only thing competing for attention.

| Look | What it is |
|---|---|
| **Meadow** (default) | Apple standard, muted emphasis — quietened streets |
| **Standard** | Apple Maps as it comes |
| **Hybrid** | Satellite photography with street names |
| **Satellite** | Photography alone |

A custom illustrated basemap is **not possible** with MapKit — there is no
stylesheet API, so it would require `MKTileOverlay`, a UIKit map view and a
third-party tile vendor. Documented in `Models/MapLook.swift` as a future
decision, not a shipped feature.

### Clustering 🟢

Seeds within **46 points** of each other on screen merge into a stack, so
clusters dissolve naturally as you zoom in. A cluster shows the newest seed on
top, up to two peeking behind it, and a count. Tapping opens a list.

### Genre filter 🟢

Filters the map to one genre. The genre list is **only the genres actually
visible to you right now** (revealed within 50 m, plus your own and collected seeds) — not a fixed menu. Ordered by your
Settings priorities.

🟡 The filter is session-only and not persisted, and it survives walking into an
area with none of that genre, leaving an empty map with no explanation.

---

## 5. The seed sheet 🟢

`Views/Explore/SeedDetailSheet.swift` — opens from the map, from a cluster
list, or from the now-playing bar.

- Large artwork, play/pause preview.
- Title, artist, genre pill, growth-stage pill.
- **Four live stats**: pickups, likes, time remaining (turns orange under
  24 h), and **distance to you, updating as you walk**.
- The planter's note, if there is one.
- **Like** — optimistic, syncs to the feed and profile lanes.
- **Collect** — or "Collected", or "Your seed", or "Too far away".
- **Open in Apple Music / iTunes** when the track has an external link.
- **The planter**, tappable through to their profile.
- **Comments** — read and write, no length limit, no threading, no pagination,
  no edit or delete.

🟡 No share affordance anywhere in the app. No comment count in the stats row.

---

## 6. Location 🟢

- **When In Use** requested after onboarding, never over the sign-in screen.
- **Always** requested separately and later, only from the onboarding
  permissions step, and only once When In Use is already granted — this is what
  auto-collect while the app is closed needs.
- Background location declared and enabled only when Always is granted *and*
  the bundle actually declares the mode.
- `activityType = .fitness`, 5 m distance filter, automatic pausing.
- **Odometer** — lifetime distance, persisted. Per-fix deltas below 2 m or
  above 120 m are discarded as jitter or vehicle travel.

🔧 **Walk simulator** — a debug-only top-bar button that wanders you at ~8 m/s
toward random points 250–450 m away, so discovery, auto-collect and refetch can
be exercised at a desk.

---

## 7. Rooms — the community feed's geography 🟢

Recently rebuilt. The feed is scoped to a **named place**, not a radius.

- Places resolve from your coordinate into a chain: **neighbourhood → city**
  (a district level exists in the model but Apple's gazetteer doesn't supply
  one, so it's usually absent).
- Every seed and every post is **stamped with its place chain at write time**,
  so filtering is an indexed membership test rather than a distance
  calculation.
- The feed tab is **named by the room** — "Toronto", "Downtown Toronto" — and
  falls back to **"Everyone"** when nothing has resolved.
- Tapping the room name **widens** it: neighbourhood → city → Everyone.
- Feed rows name the room and **never the coordinate**: *"planted a seed in
  Downtown Toronto"*. There is no Collect button and no distance in the feed —
  deliberately, so the feed can never become a better map than the map.

🟡 Place resolution currently uses `CLGeocoder` rather than boundary polygons.
That means rooms are decided by the *name* Apple returns for a point, so two
people either side of a street can land in different rooms. The polygon version
(`places` table + `ST_Contains` on write) is a server change that slots into the
same interface.

---

## 8. The social layer 🟢

### The feed

Two scopes: **Following** and the **room**.

- Cursor-paginated, **20 per page**, next page requested **8 rows early**, and
  the in-memory window is capped at **400 rows** so a long session can't grow
  without limit.
- Artwork is decoded once at the size it's drawn and cached (**400 items /
  64 MB**), which is what keeps scrolling smooth.
- Pull to refresh, including on an empty feed.
- Every row: reply, repost, like — with optimistic updates that roll back if
  the write fails, and a broadcast so the same item stays consistent across the
  feed, profile lanes and the seed sheet.
- Links in posts, replies, comments and seed notes are detected (http and
  https only, a bare "example.com" opens as https) and open in the browser.
  Nothing else in people's text is formatted: Markdown stays as typed.

### Post types

The feed is a stream of **typed events**, not posts, so a new kind of content is
a new case rather than a schema change:

- `planted` — someone planted a seed
- `collected` — someone collected one
- `text` — a written post, optionally with media and an attached seed
- `questCompleted` — modelled, not currently emitted

### Composing 🟢

- **500 characters**, live countdown.
- Up to **4** attachments — photo, video or GIF, laid out in 1/2/3/4-up grids
  with reserved height so the layout doesn't jump while loading.
- Attach one of your own seeds to a post.
- Newlines and paragraphs supported.
- The post is stamped with where it was written.

🟡 Video and GIF are stored, badged and laid out, but **only the poster frame
renders** — there is no playback yet.

### Post detail 🟢

Tapping any post pushes a full page: the post at reading size, its media, its
seed as a card, exact timestamp, reposts / likes / replies counts, the action
bar, the reply thread and a reply composer.

### Search 🟢

Magnifying glass in the feed header. Debounced keyword search across post
bodies, track titles, artists, album names and handles.

---

## 9. Profiles 🟢

### Your own

- Banner (2:1) and avatar, both uploaded and cropped in-app.
- Display name, `@handle`, bio, then one wrapping line of icon and label
  pairs: "Joined <Mon year>", an optional location (free text the person
  types, never GPS) and an optional website (host only, tappable, http(s)).
- **Favourite track** — one song pinned to your profile, chosen at signup or in
  Edit Profile, playable from the profile.
- **Meadow+ pill** beside your name when you're not subscribed; a **+ badge**
  when you are.
- **Stats row**: planted (↓), collected (↑), followers, following.
- **Your Stats** and **Edit Profile** buttons.
- **Four activity lanes**: Posts, Replies, Reposts, Likes.
- Recent seeds.

🔴 **Replies is always empty** — replies are not modelled as activities yet.

### Other people's

Same header, plus Follow / Following. Shows their recent seeds. Does **not**
show the four activity lanes.

### Follow lists 🟢

Followers and Following, paged **20 at a time**. Each row: avatar, bold name,
muted handle, a **"Follows you"** pill where true, bio, and a working
Follow / Following button.

---

## 10. Premium gates as they exist today

Re-checked 16 October 2026. All gates are off during the beta (every account is
a Founding member with Meadow+).

| Gate | Free (after paid launch) | Meadow+ | State |
|---|---|---|---|
| Planting | 3 a day within 10 a week | unlimited | 🟢 |
| Auto-plant | foreground only, counts toward the 10, max 3 a week | + background, up to 20 a day | 🟢 |
| Seed lifetime | 5 days | 30 days | 🟢 |
| Stats history | Day, Week | + Month, 6 Months, Year | 🟢 |
| Apple Music playlist export | ✗ | ✓ | 🟢 |
| Member **+** badge | ✗ | ✓ (can be switched off) | 🟢 |
| "Part of Meadow+" marker skins | ✗ | ✓ owned by Founding and Meadow+ members | 🟢 |

In the beta, Founding members already have Apple Music export, Month/6M/Year
stats and the Meadow+ marker skins. There are no season skins. Yearly is framed
as **Save 40%** against monthly. Known items still being fixed on
`fix/0.3.1-plus-guardrails`: the seed counter and limit card at paid launch, the
player's plant path, the upgrade buttons and trial-eligibility refresh.

🟢 **Quest rewards are XP.** Claiming a quest grants XP on the server (028);
levels 1 to 50 bring rank badges and, at some levels, an earned marker skin.
There are no timed skins, bonus drops or extra plants. See section 13.

---

## 11. The garden 🟢

`Views/Garden/GardenView.swift` — tab 2. **Opens on Collected**, not Planted.

- **Two modes**: Planted / Collected.
- **Map header** — a 230 pt map above the list showing every seed currently in
  the filtered list. (Uses Apple standard, not your chosen map look.)
- **Search** — over title, artist and album.
- **Filter sheet** with three facets and a live badge count:
  - **Sort (5)** — Newest, Oldest, Song A–Z, Artist A–Z, Most picked up.
  - **Growth (4)** — Any, Sprout, Bloom, Tree.
  - **Genre** — built from what's actually in your garden, so it can never
    filter to nothing.
- **Rows** — 52 pt artwork, title, artist, pickups, likes, and either when you
  collected it or how long it has left (orange under 24 h), plus inline
  preview playback.
- **Two distinct empty states** — "nothing matches those filters" (with a Clear
  button) and genuinely empty ("Find a seed on the map and walk within 50 m to collect it.").
- Pull to refresh.

🟡 The Garden's genre filter is alphabetical and ignores your genre priorities,
unlike the Explore map's.

---

## 12. Statistics 🟢

Reached from **Your Stats** on your profile — not a tab.

**Numbers**: Planted, Collected, Pickups received, Likes received, Artists
discovered, Genres discovered. All animate up from zero on appear.

**Most popular seed** — your most picked-up planting, tappable.

**Last 7 days chart** — grouped bars, planted vs collected, scrubbable: dragging
swaps the header from 7-day totals to that specific day.

**Distance section** — a deliberate Health-app clone:
- **Five timeframes: D / W / M / 6M / Y**, with a sliding selection pill.
- **Day and Week are free. Month, 6 Months and Year are Meadow+**, shown with a
  padlock and routed to the paywall.
- Headline in km to 2 decimals, labelled TOTAL for Day and DAILY AVERAGE
  otherwise. Empty days count against the average, deliberately.
- Page backwards through history with chevrons, unbounded.
- Percentage comparison against the previous period.
- Scrubbable bar chart; non-selected bars dim while scrubbing.

**Where the data comes from**: planted/collected/reach and the 7-day chart are
**real**. The distance history is **fabricated in mock mode** — 400 days of
deterministic demo walking, seeded once, never for a real backend. So on the
mock the two halves of this screen come from different realities.

🔴 A lifetime distance total is computed but rendered nowhere.

---

## 13. Quests 🟡

Reached from a trophy button in the **Explore map's top bar** — deliberately not
a tab, because it's something you do while out walking.

Three **daily** quests (from a pool of four, 20 XP each, reset at UTC
midnight), six **weekly** quests (reset Monday) and five **milestones**
(`Models/QuestRules.swift`). The server evaluates progress and grants XP when
you claim (028); on an older server the board shows progress only and promises
no reward.

| Quest | Goal | Reward |
|---|---|---|
| Forager | Collect 5 seeds this week | 60 XP |
| Green Thumb | Plant 3 seeds this week | 60 XP |
| Wanderer | Walk 2 km with Meadow open | 80 XP, plus a rare skin (Frosted Glass) the first time only |
| Eclectic Ears | Collect from 3 different genres | 50 XP |
| Good Neighbour | Like 5 seeds from other planters | 40 XP |
| All five done | Finish the five weekly quests | 50 XP |

Milestones: first seed (50 XP), plant 25 (250 XP and Eldertree), collect 100
(400 XP), walk 50 km (400 XP and Iridescent), seeds in 10 neighbourhoods
(300 XP and Sparkle). A quest's skin is granted once.

XP builds levels 1 to 50 with rank badges from Seed (level 5) to Old Grove
(50). Levels 3, 8, 12, 18, 25, 35, 45 and 50 carry a skin slot. Levels 3, 8,
18 and 25 currently map to Meadow+ skins, which a free user does not see; the
server fix is an owner decision (`docs/review-readiness/quest-rewards.md`).

---

## 14. Music playback 🟡

**This is the single most important constraint in the product.**

- **Meadow plays 30-second previews only.** There is no full-track playback
  anywhere in the app — no `ApplicationMusicPlayer`, no `SystemMusicPlayer`, no
  remote controls, no lock-screen art.
- **Switching to Apple Music does not unlock full songs.** The Apple Music
  adapter also returns `previewAssets` — a 30-second preview. The only route to
  a whole song is the **Open in Apple Music** link on the seed sheet, which
  hands you off to another app.
- Previews **stop when the app is backgrounded** — `UIBackgroundModes` declares
  `location` only, not `audio`.
- No scrubber, elapsed time, volume, queue, auto-advance or repeat.
- Loading is a real state with a spinner; an unplayable asset fails silently.

**Now-playing bar** — attached to the tab bar, only while something is loaded.
34 pt artwork, title, "*artist* · preview", play/pause, close. Tapping it opens
the seed it came from; tracks auditioned from search have no seed, so the bar
isn't tappable there.

---

## 15. Music catalogs 🟡

| Provider | Status | What it gives |
|---|---|---|
| **Preview Catalog (free)** — default | 🟢 | iTunes Search API. No key, no account, no entitlement. 30 s previews, 300×300 artwork, genre, external link |
| **Apple Music** | 🟡 dormant | Needs a **paid Apple Developer membership**, the MusicKit service enabled for the bundle id, and an Apple Music subscription on the device. Adds "Recently played". Still preview-only audio |
| **Spotify** | 🔴 | `isAvailable = false`. Selecting it shows a roadmap toast and silently keeps the iTunes catalog |
| **YouTube Music** | 🔴 | Same |

**Genre priorities** — a reorderable list from 14 fixed genres in Settings.
Feeds search result ordering and the Explore genre menu.
🟡 Never seeded during onboarding, so it is empty for every user until they find
it in Settings.

---

## 16. Playlist export 🟡

Meadow → Apple Music only. There is **no import from a playlist into Meadow**.

**Path A — Import sheet** (Explore top bar): window picker (7 / 30 / 90 days /
all time), de-duplicated by track id, new-or-existing playlist destination,
live count, skipped-track reporting. **Correctly gated on Meadow+.**

**Path B — Garden toolbar** ("Export playlist", Collected tab): exports
everything, auto-named, no destination choice, no de-duplication.

🔴 **Path B has no premium check at all.** The Garden button bypasses the
Meadow+ paywall that Path A enforces. This is a gating bug, not a design
decision.

Both require the same paid Apple Developer membership as the Apple Music
catalog, so both are dormant on the current build.

---

## 17. Artwork and performance 🟢

- Covers are decoded **once, at the size they're drawn**, via ImageIO
  downsampling, and cached in memory: **400 items / 64 MB**.
- Requests for the same cover are **coalesced** — 20 rows showing one album make
  one request.
- A synchronous cache read means an already-decoded cover paints on the **first
  frame** rather than flashing a placeholder.
- Cache keys include the render size, so the same cover at 52 pt and 150 pt are
  separate entries by design.
- 🟡 Memory only — no disk cache, so covers re-download after a cold launch.
- 🟡 Source artwork is 300×300 from both catalogs, so the 150 pt seed-sheet
  artwork is upscaled on a 3× display.

---

## 18. Distance tracking 🟢

- Recorded per **hour bucket**; a year is about 8,760 entries.
- Per-fix deltas are only counted when between **2 m and 120 m** — jitter and
  vehicle travel are discarded.
- Persisted to `meadow-distance.json`, with writes coalesced to once per second
  because walking fires location updates constantly.
- Empty buckets are emitted so chart axes stay evenly spaced.

---

## 19. Onboarding 🟢

**Welcome** → **interactive tour** → **sign-in or sign-up** → **six steps** →
account created.

### The tour 🟢

Four scenes, all running over the **live app** full-bleed — no mock phone frame.

1. **Plant** — a live 3D map orbiting the CN Tower at 9°/s with a seed planted
   at its base.
2. **Collect** — the seed sheet rises; its *Collect* button is the Next button.
3. **Garden** — an infinite self-scrolling list of collected songs.
4. **Explore** — a rotating Earth built from nine stitched MapKit snapshots,
   with 33 city seeds showing real album covers, on a 150-star field.

Tappable dot stepper, swipe navigation, Skip. Per-scene VoiceOver descriptions.

### The six steps 🟢

| # | Step | Required? |
|---|---|---|
| 1 | **Create your account** — email + password on one screen so AutoFill sees the pair | required, 8-char minimum |
| 2 | **Let's get to know you** — name, handle, avatar and banner, previewed live on a real profile header | name + handle required, photos optional |
| 3 | **What's on repeat?** — pin one song to your profile, on a spinning vinyl | optional |
| 4 | **Where should we listen?** — Preview Catalog or Apple Music | optional, pre-selected |
| 5 | **A little closer to your next favorite** — location and notifications | optional, both |
| 6 | **The world is already playing** — the globe falls out of orbit onto your real coordinate | — |

The account is created **once, at the very end**, so a failure rewinds without
losing the draft.

🟡 Handle availability is never checked.
🟡 Genre priorities are never asked for here, so they are empty for every user
until they find them in Settings.

---

## 20. Accounts and auth 🟡

| Method | State |
|---|---|
| Email + password sign-up / sign-in | 🟢 against the server |
| Sign out | 🟢 |
| **Delete account** (App Store 5.1.1(v)) | 🟢 three-step confirmation, only clears locally after the server confirms |
| **Sign in with Apple** | 🔴 fully coded, permanently hidden — needs a paid developer account to sign the entitlement |
| **Email verification** | 🔴 does not exist in the app |
| **Password reset / forgot password** | 🔴 does not exist anywhere |

**Token model**: a long-lived session token in the Keychain, plus a short-lived
PostgREST JWT minted from it and refreshed a minute before expiry.

🔴 **The app ships pointed at the mock by default.** `usesSupabase` defaults to
false, so out of the box: the email and password typed during onboarding are
**silently discarded**, sign-in fails, and Settings hides Sign out and Delete
account entirely.

---

## 21. Settings 🟢

Seven sections, reached from the profile toolbar.

1. **Music provider** — four options, two real, two showing a "Soon" chip.
2. **Gameplay** — Auto-collect (default on), Notifications (default off;
   reverts if the OS denies).
3. **Genre priorities** — reorderable, deletable, add from 14 fixed genres.
4. **Account** — only when a real backend is configured.
5. **Membership** — Free / Meadow+ status, through to the subscription screen.
6. **Backend** — 🔴 a developer row shipped in release builds: an "Active
   backend" readout, a "Use Meadow server" toggle that **only takes effect
   after a relaunch**, and, when unconfigured, instructions telling the *user*
   to edit a Swift file.
7. 🔧 **Developer** — re-scatter demo seeds, reset all data.
8. **About** — version, hardcoded as `0.1.0` rather than read from the bundle.

---

## 22. Subscription plumbing 🟢

**StoreKit 2**, fully implemented — this is one of the most complete parts of
the app.

- Two products, already defined (ids are lowercase):
  - `com.dnadarevic.meadow.plus.monthly` — **$4.99 / month**, no introductory offer
  - `com.dnadarevic.meadow.plus.yearly` — **$35.99 / year**, 1-week free trial
- Sandbox and TestFlight purchases will not grant Meadow+ until public release
  (server flag in progress). See `PRICING.md`.
- Live transaction listener for renewals, Ask-to-Buy and cross-device
  purchases.
- Real entitlement checking including revoked, expired and billing-retry
  states, with human labels ("Active — billing issue", "Payment failed").
- Restore purchases; Apple's own manage-subscription sheet.
- Yearly saving computed live from the two prices, never hardcoded.
- Terms of Use and Privacy Policy links for Guideline 3.1.2.

**Paywall** — six contextual reasons, each with its own headline naming the
thing you were just trying to do. Backdrop photo, scrim that deepens under
Reduce Transparency, plan rows with yearly pre-selected, intro-offer-aware CTA.

🔴 `PaywallReason.subheadline` — six pieces of copy written, never rendered.
🔴 `.seedLifetime` — a reason that is never presented by anything.
🔴 Three of the four local paywall sheets are dead code.
🔴 `MeadowUpsell.Style.card` — built, never used anywhere.

---

## 23. Profiles, cosmetics and follow — additions

**Edit Profile** — identity (name, handle, bio, no bio cap), website (http or
https, "example.com" saved as https, 100 characters) and location (free text,
40 characters), avatar, banner,
favourite track, marker skin. Photos go through a real cropper: pan and pinch,
zoom clamped 1–6×, the crop window can never show empty corners, 1:1 circular
for avatars and 2:1 for banners so nothing is re-cropped later. Orphaned
uploads are swept on both save and cancel.

**Media limits** — avatar 512 px, banner 1600 px, post media 2048 px, JPEG
q 0.85–0.95.

🔴 **Profile photos never leave the device.** A remote media store exists but
`AppModel.media` is hard-wired to the local one, and the server backend
explicitly nulls file URLs. On the real server your avatar means nothing to
anyone else.
🔴 **`favoriteTrack` doesn't round-trip on the server** — no column, never
written.
🔴 **`is_premium` doesn't exist on the server either**, so the member badge can
never appear on a real profile.

---

## 24. Notifications 🟡

**Local only.** Two types, both gated on the Settings toggle:

- *"Your seed was picked up! 🌱"* — 🔴 currently fired only by the mock
  community simulation, so it never happens on a real backend.
- *"Quest complete: … 🏆"*

No remote push, no device tokens, no categories, actions, badges or deep links.
Push needs a paid developer account and a server, and the local pipeline is
deliberately shaped so swapping in APNs changes only the delivery.

---

## 25. What is dev-only, dead or broken — the full list

Everything flagged above, in one place, for triage.

**Sells something that doesn't happen**
1. 🔴 Marker skins are selectable, premium-gated, persisted **and advertised on
   the paywall** — but no renderer reads them. "How your planted seeds look on
   everyone's map" is not true.
2. 🔴 All five quest rewards are inert strings.
3. 🔴 The Garden's "Export playlist" button **bypasses the Meadow+ paywall**
   that the Import sheet enforces.

**Won't work against the real server**
4. 🔴 `is_premium` — no column, so no member badge, ever.
5. 🔴 `favoriteTrack` — no column, silently dropped.
6. 🔴 Profile photos stay on-device.
7. 🔴 The feed, profile lanes and post writes are all server stubs returning
   empty.
8. 🔴 Seed-pickup notifications only fire from the mock simulation.

**Coded but switched off**
9. 🔴 Sign in with Apple — needs a paid developer account.
10. 🟡 Apple Music catalog, recently-played and playlist export — same.
11. 🔴 Spotify and YouTube Music — silently fall back to iTunes.

**Missing outright**
12. 🔴 No password reset, no email verification in the app.
13. 🔴 No full-track playback anywhere, on any provider.
14. 🔴 Reply threading — the lane's own empty state admits it.
15. 🔴 No block, report or mute. No content moderation of any kind.
16. 🔴 No share affordance anywhere.
17. 🔴 Terms of Use and Privacy Policy URLs are linked from the paywall but the
    pages do not exist.

**Dead code**
18. 🔴 `PaywallReason.subheadline`, `.seedLifetime`, `MeadowUpsell.card`, three
    local paywall sheets, `StatsSummary.distanceKm`,
    `DistanceSection.showPaywall`, `LocationService.odometerMeters`,
    `AppModel.exportCollectedToPlaylist`'s unreachable twin, and the
    `questCompleted` feed event that nothing ever constructs.

**Shipped to users but meant for you**
19. 🔴 The Settings → Backend section, including instructions to edit a Swift
    file.
20. 🔴 Version hardcoded to `0.1.0`.

**Dev only** 🔧
21. Walk simulator, re-scatter demo seeds, reset all data, "Simulate Meadow+".
22. The 40-second community simulator and 400 days of fabricated distance
    history — both mock-backend only.
