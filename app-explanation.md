# Meadow — App Bible

> **What this is.** The single source of truth for what Meadow is, how it is
> built, and where it stands. Anyone — a contributor, a future me, an AI agent —
> should be able to read this and understand the project without asking.
>
> Last verified against the code on **10 September 2026**. It replaces an
> earlier version of this file that described *sound-seed*, an Ionic/Capacitor
> prototype backed by Spotify. **None of that is true any more.** Meadow is a
> native SwiftUI app on a self-hosted Postgres backend, and it plays previews
> from Apple's catalogue. If something here disagrees with the code, the code
> wins — and this file is wrong and should be fixed.

---

## 1. What Meadow is

**A song, left in a real place, found by walking there.**

You plant a track at a coordinate. It stays there. Somebody else has to
physically be within 500 metres to see that something is there, and 50
metres to hear it and take it. Think Pokémon Go, but the thing you catch is music somebody chose to leave for you.

The loop, in full:

1. **Plant.** Search a catalogue, pick a track, drop it where you are. Add a
   note if you want. Free accounts get an allowance after paid launch (3 a day within 10 a
   week); Meadow+ does not.
2. **Grow.** A seed passes through *sprout → bloom → tree* as it ages and as
   people pick it up. The marker on the map changes with it.
3. **Discover.** Walk. Seeds inside 500 m appear on your map as mystery markers. Outside it, they
   do not exist for you — no browsing the world from your sofa.
4. **Collect.** Standing close enough, you can take it. It joins your garden.
5. **Talk.** Seeds carry comments. Posts carry replies, likes and reposts.

### The one rule everything else follows

**You cannot get at a seed without going where it is.** Every feature is
checked against that. It is why the social feed names a *neighbourhood* and
never a coordinate — a feed that printed locations would be a better map than
the map, with no walking involved, and the app would be over.

---

## 2. Repository layout

```
infinite-cassini/
├── Meadow/           the iOS app — the only shipping product
│   ├── Meadow/       119 Swift files, ~21k lines
│   ├── Meadow.xcodeproj
│   ├── Tests/        standalone checks, compiled with swiftc
│   └── docs/         FEATURES, PRICING, SHIPPING, DEPLOYMENT, PROXIMITY-REVEAL
├── Misc/             not part of the app
│   ├── sound-seed/   the retired Ionic prototype, kept for reference only
│   ├── meadow-docs/  a Vue docs site, unused
│   └── …             Ionic leftovers (ionic.config.json, lockfiles)
├── .claude/          agent personas + project config (must stay at the root;
│                     Claude Code discovers it there)
└── app-explanation.md
```

The backend lives in a **separate repository**: `~/personal/sheepjet`, under
`services/meadow/`. It is deployed to a Mac mini. See `Meadow/docs/DEPLOYMENT.md`.

---

## 3. Architecture

### The app

SwiftUI, iOS 26, no third-party dependencies. One `@Observable AppModel` owns
app state and is injected through the environment. Every screen reads it; no
screen owns a network client.

Five tabs — `explore`, `garden`, `feed`, `profile`, plus `plant`, which is not a
destination but a button that opens the composer appropriate to where you are.
The map and the garden are places you *leave* something; the feed and your
profile are places you *say* something.

**The backend is a protocol.** `MeadowBackend` has two implementations:

| | |
|---|---|
| `PostgRESTBackend` | the real server, over plain `URLSession` |
| `MockBackend` | a complete offline demo world, DEBUG only |

The mock is not a stub. It has a simulated community that plants and collects
while you watch, and it exists so the app can be developed and demonstrated
with no network and no account. A release build never reaches it.

**Identity** is `MeadowAuth`, implemented by `BetterAuthClient`. Two tokens are
in play and they are not interchangeable: a long-lived session token in the
Keychain, and a short-lived PostgREST JWT minted from it whose claims RLS
reads. Only the session token is persisted.

### The server

| Piece | What it is |
|---|---|
| Postgres 16 + PostGIS | seeds, activity, profiles, moderation. Row-level security throughout |
| PostgREST | the data API. Filtering is enforced by the database, not by politeness in the client |
| Better Auth | sign-up, sign-in, sessions, password reset, email verification |
| Cloudflare Tunnel | the only way in. Containers bind to loopback; there is no open port |

Four migrations: `001_schema`, `002_activity`, `003_marker_skin`,
`004_moderation`. Applied by `migrate.sh`, which keeps a ledger — `docker`'s
init directory only runs on an empty volume and would silently do nothing.

**Reads are filtered in the views, not in the app.** Blocks, mutes and reports
are applied inside `activity_feed`, `activity_comments_with_authors` and
`nearby_seeds_v2`, so one predicate each covers the whole app — including
screens nobody has written yet. Hiding blocked content on the phone leaves it
arriving in counts, in search and in notifications.

---

## 4. Music

Meadow plays **30-second previews**. It does not host, sell, or hand over a
recording, and it never will — that is not a limitation to engineer around, it
is the licensing reality.

Two catalogue providers behind one `MusicCatalog` protocol:

- **Preview Catalog** (iTunes Search API) — works for everyone, no account
- **Apple Music** (MusicKit) — needs the user's own subscription, and enables
  playlist export

A seed stores the whole track payload rather than a provider id, so changing
provider is not a migration.

---

## 5. Meadow+

$4.99/month (`com.dnadarevic.meadow.plus.monthly`, no intro offer) or
$35.99/year (`com.dnadarevic.meadow.plus.yearly`) with a **1-week free trial** (Save 40%).
The paywall preselects yearly. (A $0.99 first month was proposed and not
adopted; see `Meadow/docs/PRICING.md`.)

During the beta paid launch is off: every account made before paid launch is a
Founding member with Meadow+, limits are off and nothing is sold. Paid launch is
planned for around 31 October 2026.

What Meadow+ adds:

| Perk | Where it lives |
|---|---|
| No planting limit (free: 3 a day within 10 a week) | `AppModel.dropsRemaining` |
| Background auto-plant, up to 20 a day | auto-plant |
| Seeds live 30 days instead of 5 | `GameRules.premiumSeedLifetime` |
| Export your garden to an Apple Music playlist | `AppleMusicPlaylistExporter` — needs MusicKit enabled |
| Stats history: month, 6 months, year | `StatsTimeframe.requiresPremium` |
| "Part of Meadow+" marker skins, and the + beside your name (can be switched off) | `MarkerSkin`, `MemberBadge` |

StoreKit 2 throughout: a lifetime transaction listener, revoked and
billing-retry states, restore, and Apple's own manage-subscription sheet.
Entitlement is mirrored onto `profiles.is_premium` so that other people's
copies of your profile know about it — without that, the badge could never
render for the audience it exists for.

**The positioning, which the paywall states out loud:** collecting is free
forever. Meadow+ is for the people who leave the songs.

---

## 6. Decisions worth not relitigating

Each of these was reached the hard way. Changing one means understanding why it
is there first.

- **Codable needs tolerant decoders.** Swift's synthesised `init(from:)` throws
  on a missing key *even when the property has a default*, so adding one field
  silently wipes everything already on disk. `Seed`, `UserProfile`,
  `ActivityActor` and the mock database all decode field-by-field, declared in
  an **extension** so the memberwise initialiser survives.
- **`URLSession.shared` replays cookies.** Better Auth's origin check only fires
  on requests carrying one, and a native app sends no `Origin` header — so
  every request after sign-up was rejected 403. The auth client uses an
  ephemeral session with cookies refused outright.
- **A repost is its own timeline entry**, not a filter over the original. That
  is what lets you resurface your own old post while the original stays where
  it was written. Both entries share an `id`, so lists key on `timelineID`.
- **Likes are keyed on the activity, not the seed.** A seed's activity id *is*
  its seed id, so liking from the map and from the feed write the same row.
- **Video needs HTTP range support.** `AVPlayer` asks for a byte range before
  it will play and reads a whole-file 200 as a server that cannot seek.
- **The tab bar's height is measured, not guessed.** `TabBarInsetProbe` reads
  the real safe-area inset; every hardcoded guess was wrong on some device.
- **`GlassEffectContainer` must outlive its glass child** or the transition
  degrades to a fade.

---

## 7. Where it stands

Working end to end on real infrastructure: accounts with verified email,
password reset, the full plant/collect loop, the social feed with posts,
replies, likes and reposts, moderation, subscriptions, and nightly encrypted
backups.

**`Meadow/docs/SHIPPING.md` is the live pre-submission list.** As of today it
comes to: an empty map in Cupertino for App Review, the intro offer still to be
configured in App Store Connect, and profile photo upload. Everything else on
that list is done.

Not built, deliberately: notifications in production, reply threading beyond one
level, Creator and Business tiers, and full-track playback — which is not
possible and should never be promised.
