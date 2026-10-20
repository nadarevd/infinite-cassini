# Nameplates in 1.0: shared contract between lanes

Owner decision 2026-10-20: nameplates ship in 1.0 (submit by 29-30 Oct, paid launch 4 Nov).
Design reference: design/quests-2 docs/quests-2/SPEC.md; art source: scratchpad nameplates-v3/index.html (published preview).

## Scope
- 25 nameplates. FREE for everyone (owned by every account): Weather (Sunset, Snowfall, Thunderstorm, Aurora, Night Stars, Golden Hour, Fog), Nature (Clouds, Rain, Meadow), Cities (Toronto, Chicago, New York, Baltimore, Montreal, Vancouver, Seattle, San Francisco, Boston, Los Angeles, Miami, Washington DC).
- EARNED through quests: Fantasy (Sakura Branch, Ember, Starfield).
- Shown: seed author row on the full Now Playing page (SeedPlayerView), the user's own profile header and public profiles. Picker: profile settings (next to marker skins), with live preview; locked ones show how to earn.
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
- MyProfileView / PublicProfileView header → NameplateView.
- Settings › Profile › Nameplate picker (grid by group, previews, locked fantasy with earn_hint, equip via RPC, optimistic with rollback).
- Quests: reward chip on the quests that grant a fantasy nameplate, and a reveal when earned (reuse the existing reward celebration).
