# Nameplates in 1.0: shared contract between lanes

Owner decision 2026-10-20: nameplates ship in 1.0 (submit by 29-30 Oct, paid launch 4 Nov).
Design reference: design/quests-2 docs/quests-2/SPEC.md; art source: scratchpad nameplates-v3/index.html (published preview).

## Scope
- 25 nameplates. FREE for everyone (owned by every account): Weather (Sunset, Snowfall, Thunderstorm, Aurora, Night Stars, Golden Hour, Fog), Nature (Clouds, Rain, Meadow), Cities (Toronto, Chicago, New York, Baltimore, Montreal, Vancouver, Seattle, San Francisco, Boston, Los Angeles, Miami, Washington DC).
- EARNED through quests: Fantasy (Sakura Branch, Ember, Starfield).
- Shown: only the seed author row on the full Now Playing page (SeedPlayerView), with the planter's badges right after the name inside the plate. Not on profile headers in 1.0. Picker: profile settings (next to marker skins), with live preview; locked ones show how to earn.
- Not in 1.0: Dew/Water, mission redesign, nameplates in feed rows/comments (can come after).
- Names: city nameplates are named by city only, never by landmark, everywhere.

## IDs (stable, lowercase)
sunset, snowfall, thunderstorm, aurora, nightstars, golden, fog, clouds, rain, meadow, toronto, chicago, newyork, baltimore, montreal, vancouver, seattle, sanfrancisco, boston, losangeles, miami, washingtondc, sakura, ember, starfield. A profile with no nameplate equipped shows the plain row (null).

## Server (sheepjet, lane S)
- `nameplate_catalog` table: id, name, grp ('weather'|'nature'|'city'|'fantasy'), availability ('free'|'earned'), earn_hint text, sort, active bool, art_version int, art jsonb (scene data, see Renderer). Inactive rows are not returned at all.
- `user_nameplates` (user_id, nameplate_id, source 'free'|'quest', acquired_at). Free ones are implicit: free = owned by everyone (no rows needed); earned ones get rows.
- `profiles.nameplate_id` (nullable FK), exposed in `profiles_with_stats` and `search_profiles` as `nameplate_id`.
- RPCs: `nameplate_catalog()` → rows [{id,name,grp,availability,earn_hint,sort,art_version,art}] (authenticated + anon read ok); `my_nameplates()` → [nameplate_id] owned (free + earned); `equip_nameplate(nameplate_id text or null)` → error MWN01 if not owned/inactive.
- Quest rewards grant fantasy nameplates (lane S + Q decide the quests; grants via the existing quest claim path, idempotent).
- Server-delivered content rules (owner, 2026-10-20): data only, no code; nothing hidden (inactive = absent); disclosed in review notes.

## Renderer (app, lane R)
- `art` is a declarative scene: a JSON document of layers (shape paths in SVG path syntax, fills incl. linear/radial gradients, opacity, transforms) and animations from a fixed set (drift, fall, twinkle, sway, bob, ripple, rise, flash, blink, pulse, fly, shimmer, curtain, flame, rays, cyc colour cycle, slide, gust, shoot) with parameters. Drawn by SwiftUI Canvas + TimelineView. No code is ever downloaded.
- Public API for lane U: `NameplateView(nameplateID: String?, name: String, subtitle: String?, avatar: some View, size: .full | .compact)`; `NameplateStore` (observable) loads `nameplate_catalog()` + `my_nameplates()`, caches the catalog on disk, and ships a bundled copy of all 25 scenes so it works offline and before the first fetch.
- Respects Reduce Motion (static first frame), pauses when offscreen / app inactive, smooth on an iPhone SE-class device with several plates visible.

## UI (app, lane U)
- SeedPlayerView author row → NameplateView with the planter's nameplate_id.
- MyProfileView / PublicProfileView header: no nameplate in 1.0.
- Settings › Profile › Nameplate picker (grid by group, previews, locked fantasy with earn_hint, equip via RPC, optimistic with rollback).
- Quests: reward chip on the quests that grant a fantasy nameplate, and a reveal when earned (reuse the existing reward celebration).

## Quest rewards and server shapes (lane S, sheepjet 051_nameplates.sql)
Fantasy nameplates are granted by the existing claim_quest path (triggers on the claim ledger and on the level), idempotent, recorded in user_nameplates with source 'quest'. Players who already qualified were backfilled.

| Nameplate | Earned by | earn_hint | Why |
|---|---|---|---|
| sakura (Sakura Branch) | Reaching level 10 | Reach level 10 in Quests. | Level 10 is 1,800 XP, about three weeks of dailies and weeklies for a regular player; every activity counts toward it. |
| ember (Ember) | Claiming the Plant 25 seeds milestone (plant-25) | Claim the Plant 25 seeds milestone in Quests. | Rewards planting, the core goal of Quests 2.0; 25 seeds fits inside three weeks on the free plan (10 a week). |
| starfield (Starfield) | Claiming the Walk 50 km milestone (walk-50k) | Claim the Walk 50 km milestone in Quests. | Rewards exploring with the app open; about 2.5 km a day for three weeks. |

The level 10 reward has no claim of its own: it arrives on whichever claim crosses level 10. claim_quest's response is unchanged (no new_nameplates field); the app should refresh my_nameplates() after a claim and reveal any new fantasy id.

RPC shapes:
- `rpc/nameplate_catalog` (no args, anon or authenticated) → `[{"id":"sunset","name":"Sunset","grp":"weather","availability":"free","earn_hint":null,"sort":10,"art_version":1,"art":{}}, ...]` ordered by sort. art is `{}` until the owner runs sql/data/nameplate_art.sql generated by lane R (bump art_version with every art change).
- `rpc/my_nameplates` (no args, authenticated) → `["sunset","snowfall",...,"sakura"]` (JSON array of ids, free plus earned, active only).
- `rpc/equip_nameplate` `{"nameplate_id":"toronto"}` or `{"nameplate_id":null}` → `{"nameplate_id":"toronto"}` / `{"nameplate_id":null}`; error code MWN01 if not owned, unknown or inactive; 42501 signed out.
- `profiles_with_stats.nameplate_id` and `rpc/search_profiles` rows carry `nameplate_id` (null when none, or when the worn one is inactive). profiles.nameplate_id is not PATCHable; use the RPC.
