# SoundSeed — App Bible

> **Purpose of this document:** This is the single source of truth for what SoundSeed is, how it works technically, and where it's headed. Any future conversation, contributor, or AI agent should be able to read this file and understand the entire project without asking clarifying questions.

---

## 1. What Is SoundSeed?

SoundSeed is a location-based music discovery app. Users walk around a city and interact with **seeds** — geolocated markers on a map, each containing a song. Think Pokémon Go, but for music.

**Core loop:**
1. A user searches for a song on Spotify and **drops a seed** at their current location. Maybe they drop "HOME" by BTS next to their favourite café.
2. That seed sits on the map at those GPS coordinates for a definitive amount of time (duration may vary for free vs. paid users).
3. Other users physically walking nearby **discover the seed** on their map and can **collect it** — adding it to their personal library.
4. Seeds only appear when you're within ~200 meters (like Pokémon appearing/disappearing based on proximity).

**Why it matters:** Music recommendations today are algorithmic and impersonal. SoundSeed makes discovery *physical and human*. Picking up a song someone left at Yonge-Dundas Square feels different from an algorithm suggesting it. There's context, place, and intent behind every recommendation.

---

## 2. Tech Stack

| Layer | Technology | Purpose |
|-------|-----------|---------|
| Frontend framework | **Vue 3** (Composition API, `<script setup>`) | UI components and reactivity |
| Mobile framework | **Ionic 8** (`@ionic/vue`) | Native-feeling UI components, tab navigation, modals, gestures |
| Native bridge | **Capacitor** (`@capacitor/geolocation`, `@capacitor/ios`) | GPS access on native devices |
| State management | **Pinia** (v3) | Stores for auth, map, seeds |
| Map rendering | **Mapbox GL JS** (v3) | Interactive map with clustering, custom markers |
| Backend / DB | **Supabase** (PostgreSQL + PostGIS) | Auth (Spotify OAuth), seed CRUD, geospatial queries (`nearby_seeds` RPC) |
| Music data | **Spotify Web API** | Song search, track metadata, album art |
| Styling | **Tailwind CSS 3** + Ionic CSS variables | Utility-first styling with Ionic dark mode |
| Build tool | **Vite 5** | Dev server (port 3000), build, HMR |
| Testing | **Vitest** (unit), **Cypress** (e2e) | Not heavily used yet |

---

## 3. Project Structure

```
sound-seed/
├── src/
│   ├── App.vue                    # Root — just <ion-app><ion-router-outlet />
│   ├── main.ts                    # Bootstraps Vue + Ionic + Pinia + Router
│   ├── supabase.ts                # Supabase client singleton
│   │
│   ├── router/
│   │   └── index.ts               # Route definitions + auth guard
│   │
│   ├── stores/                    # Pinia stores (the brain of the app)
│   │   ├── auth.ts                # User session, Spotify OAuth, sign in/out
│   │   ├── map.ts                 # Mapbox instance, markers, tracking, simulation
│   │   └── seeds.ts               # Seed CRUD, nearby fetching, garden data
│   │
│   ├── composables/
│   │   └── useLocation.ts         # GPS abstraction (Capacitor → browser fallback)
│   │
│   ├── services/
│   │   └── spotify.ts             # Spotify API search (uses provider token from Supabase OAuth)
│   │
│   ├── views/                     # Full-page views (one per route)
│   │   ├── LoginPage.vue          # Spotify OAuth login
│   │   ├── TabsPage.vue           # Tab bar shell (Tab 1 / Tab 2 / Tab 3)
│   │   ├── Tab1Page.vue           # Exploration map — drop seeds, discover nearby
│   │   ├── Tab2Page.vue           # Garden — your dropped + collected seeds on a map
│   │   └── Tab3Page.vue           # Placeholder (future: stats/profile/feed)
│   │
│   ├── components/                # Reusable UI pieces
│   │   ├── Searchbar.vue          # Search overlay on Tab1 — searches Spotify, opens DropSeedModal
│   │   ├── BaseItemList.vue       # Generic track list (used by search results)
│   │   ├── DropSeedModal.vue      # Confirm seed drop — shows track info + message field
│   │   ├── SeedInfoModal.vue      # Seed detail view — shown when tapping a seed marker
│   │   ├── MapSeedMarker.vue      # Custom Vue-rendered marker for individual seeds on the map
│   │   ├── CollectedSeedsSheet.vue# (Legacy) Bottom sheet for garden — replaced by Tab2 inline panel
│   │   ├── ProfileAvatar.vue      # Avatar button that opens ProfileModal
│   │   ├── ProfileModal.vue       # Profile sheet — avatar, stats, logout
│   │   └── ExploreContainer.vue   # Ionic default placeholder component
│   │
│   └── theme/
│       └── variables.css          # Tailwind directives + Ionic theme overrides
│
├── seed_data.sql                  # Test SQL: 4 fake users, ~10 seeds across Toronto
├── index.html                     # Entry point
├── vite.config.ts                 # Vite config (aliases, port 3000, vitest)
├── tailwind.config.cjs            # Tailwind config
├── tsconfig.json                  # TypeScript config
└── package.json                   # Dependencies and scripts
```

---

## 4. Foundational Systems (Deep Dive)

### 4.1 Authentication (`stores/auth.ts`)

- **Provider:** Supabase Auth with Spotify OAuth.
- **Flow:** User clicks "Sign in with Spotify" → Supabase redirects to Spotify → callback returns to `/login` → auth store picks up the session.
- **Scopes requested:** `user-read-email`, `user-library-read`, `playlist-modify-public`, `playlist-modify-private`, `user-read-private`.
- **State:** `user` (Supabase `User` object), `loading` (true until first auth check completes).
- **Route guard** (`router/index.ts`): Every non-`/login` route checks `authStore.user`. If no user and no active session, redirects to `/login`. If user is already logged in and hits `/login`, redirects to `/tabs/tab1`.
- **Spotify token access:** The Spotify provider access token lives at `user.identities[0].identity_data.provider_access_token` or `session.provider_token`. The `spotify.ts` service tries both paths.
- **Known limitation:** Spotify tokens expire. If a search returns 401, the app shows a toast and forces re-login. There is no silent refresh — this is a Supabase OAuth limitation for Spotify.

### 4.2 Map Store (`stores/map.ts`)

This is the most complex store. It manages the Mapbox GL map instance used on Tab1 (the exploration map).

**Design principle:** The map store is designed to be modular — each action is a self-contained function that interacts with the Mapbox API. This makes it easy to add, remove, or modify map behaviours without side effects.

#### State
| Field | Type | Purpose |
|-------|------|---------|
| `instance` | `shallowRef<mapboxgl.Map>` | The Mapbox map object. `shallowRef` prevents Vue from deeply observing Mapbox internals (which would be expensive). |
| `userLocation` | `ref<{lat, lng}>` | Current user GPS coordinates. Updated by real tracking or simulation. This is the **single source of truth** for "where is the user right now" — the seeds store watches this to decide when to refetch. |
| `isMapReady` | `ref<boolean>` | True after map `load` event fires and all layers are configured. |
| `isTrackingUser` | `ref<boolean>` | Whether the camera follows the user. Set to `false` on manual drag, `true` on `centerOnUser()`. |
| `isSimulating` | `ref<boolean>` | Whether the dev simulation is running. |
| `activeMarkers` | `shallowRef<Map<id, Marker>>` | Currently rendered Vue seed markers (synced with Mapbox clustering). |
| `userMarker` | `shallowRef<Marker>` | The blue pulsing dot showing user location. |

#### Key Actions

**`initMap(containerId, appContext)`**
- Creates the Mapbox instance in the given DOM container.
- Gets initial GPS position.
- Adds the user location marker (blue dot with ping animation).
- Configures the `seeds` GeoJSON source with clustering enabled.
- Adds three layers: `clusters` (green circles), `cluster-count` (number labels), `unclustered-point` (invisible, used for marker sync).
- Registers event handlers for cluster clicks, map drag (disables tracking), and data updates.
- Starts continuous GPS tracking.
- Stores the Vue `appContext` so dynamically rendered markers can access Pinia stores.

**`startTracking()` / `stopTracking()`**
- Uses `useLocation().watchPosition()` to listen for GPS changes.
- On each update: updates `userLocation`, moves the blue dot, and (if tracking) eases the camera to follow.
- If simulation is active, real GPS updates are ignored.

**`syncMarkers()`**
- Called on every map `move`/`moveend`/`data` event.
- Queries Mapbox for features in the `unclustered-point` layer that are currently in view.
- Creates/removes Vue-rendered `MapSeedMarker` components using `render()` and `h()` (avoids creating a full Vue app per marker).
- Attaches the stored `appContext` to each vnode so markers can use Pinia stores.

**`updateSeedsSource(geojson)`**
- Pushes new GeoJSON data to the `seeds` source.
- If the map isn't ready yet, buffers the data in `pendingGeoJSON` and applies it on load.

**`centerOnUser()`**
- If simulation is running, **stops it first** and does a fresh GPS read.
- Otherwise uses the cached `userLocation`.
- Flies the camera to the user's position and re-enables tracking.
- This is the "reset" button — it always returns you to your real location.

**`startSimulation()` / `stopSimulation()`** *(Dev only)*
- Picks a random point ~400m away from current position.
- Moves `userLocation` toward it at ~40 km/h (configurable) in 100ms ticks.
- When it reaches the destination, picks a new random point and continues.
- The `userLocation` updates trigger the Tab1 watcher → `seedStore.loadNearbySeeds()`, so you see seeds appear/disappear as if you were driving around.
- Click the locate button to stop simulation and snap back to real GPS.

**`destroyMap()`**
- Stops tracking, stops simulation, removes all markers, destroys the Mapbox instance.

#### Module-level helpers (private)
- `getDistanceMeters(lat1, lon1, lat2, lon2)` — Haversine distance.
- `getRandomPointNearby(center, radiusMeters)` — Random point at given radius using bearing offset.

#### Important: Tab1 owns this store
Only Tab1 uses the map store's `initMap`. Tab2 has its own separate Mapbox instance (see below). This is because:
1. Mapbox ties its WebGL canvas to a specific DOM container — you can't move it between tabs.
2. Ionic keeps inactive tab DOM alive but hidden — a map can't initialize in a hidden container.
3. Tab1 (exploration, zoom 17, tracking, seeds nearby) and Tab2 (garden, zoom 13, all your seeds) serve fundamentally different purposes.

### 4.3 Seeds Store (`stores/seeds.ts`)

Handles all seed data operations.

#### State
| Field | Type | Purpose |
|-------|------|---------|
| `nearbySeeds` | `ref<Seed[]>` | Seeds near the user's current location (for Tab1 map). |
| `gardenSeeds` | `ref<Seed[]>` | All seeds the user dropped or collected (for Tab2). |
| `isLoading` | `ref<boolean>` | Loading state for UI spinners. |
| `lastFetchLocation` | `ref<{lat,lng}>` | Last position where `loadNearbySeeds` ran. Used to skip re-fetches if user hasn't moved enough. |

#### Key Actions

**`dropSeed(track, message)`**
- Gets current GPS position.
- Adds a small random offset (~5m) to prevent exact stacking of seeds at the same spot.
- Inserts into Supabase `seeds` table with WKT `POINT(lng lat)` format.
- Pushes the new seed into `nearbySeeds` and syncs the map.

**`loadNearbySeeds(force?)`**
- Called by Tab1's watcher on `mapStore.userLocation` changes.
- Optimization: skips the API call if the user hasn't moved more than 200m since the last fetch (unless `force=true`).
- Calls the Supabase RPC `nearby_seeds(lat, long, radius_meters)` — a server-side PostGIS query.
- Updates `nearbySeeds` and calls `syncMapWithSeeds()`.

**`syncMapWithSeeds()`**
- Filters `nearbySeeds` to only those within `radiusMeters` (200m) of the user.
- Converts to GeoJSON FeatureCollection and pushes to `mapStore.updateSeedsSource()`.
- Seeds with IDs starting with `mock-` bypass the distance filter (for dev testing).

**`fetchGardenSeeds()`**
- Fetches all seeds placed by the current user from Supabase.
- Fetches collected seeds via the `collections` table (JOIN on `seeds`).
- Marks seeds as `is_placed: true` or `is_collected: true` for filtering in Tab2.

**`collectSeed(seedId)`**
- Inserts into the `collections` table. Returns `'collected'`, `'already'` (unique violation), or `'error'`.
- Used by both the manual collect button (SeedInfoModal) and auto-collect.

**`autoCollectNearbySeeds()`**
- Runs on every `userLocation` update (same watcher as `loadNearbySeeds`).
- Loops `nearbySeeds`, auto-collects any within 25m that aren't in the local `collectedSeedIds` set.
- Shows a toast on successful collection. Silently ignores duplicates/errors.
- Gated behind `autoCollectEnabled` ref (currently `true` — flip to `false` for free tier).

#### Seed Interface
```typescript
interface Seed {
    id: string;
    user_id: string;
    spotify_track_id: string;
    track_name: string;
    artist_name: string;
    album_art_url: string;
    message?: string;
    location: string;       // WKT "POINT(lng lat)" or GeoJSON from PostGIS
    created_at: string;
    expires_at?: string;    // Default: created_at + 7 days
    pick_ups?: number;      // COUNT of collections on this seed
    is_collected?: boolean;  // Added client-side for garden filtering
    is_placed?: boolean;     // Added client-side for garden filtering
    collected_at?: string;
}
```

#### Location parsing
Seeds come from the DB with location as either:
- WKT string: `"POINT(-79.3806 43.6577)"`
- Parsed object: `{ type: "Point", coordinates: [-79.3806, 43.6577] }`

The `parseLocation()` helper handles both formats.

### 4.4 Location Composable (`composables/useLocation.ts`)

Abstracts GPS access with a cascading fallback strategy:

1. **Capacitor Geolocation** (high accuracy, 8s timeout) — works on native iOS/Android.
2. **Capacitor Geolocation** (low accuracy fallback) — faster, network-based.
3. **Browser `navigator.geolocation`** — works in web dev mode.
4. **Default location** (AURA Condos, Yonge & Gerrard, Toronto) — last resort if all fail.

Provides two functions:
- `getCurrentPosition()` — One-shot GPS read. Returns `{ latitude, longitude }`.
- `watchPosition(callback)` — Continuous GPS tracking. Returns a watch ID for cleanup.

### 4.5 Tab System (`views/TabsPage.vue` + Ionic Router)

Ionic's tab system has important behaviours that affect the whole app:

- **Tabs are persistent.** When you switch from Tab1 to Tab2, Tab1 is NOT destroyed — it's hidden via CSS (`display: none` on the `ion-router-outlet` child). This means `onMounted` runs once, but `onIonViewDidEnter` runs every time the tab becomes visible.
- **Maps need visible containers.** Mapbox GL requires the container element to be visible to create its WebGL canvas. This means:
  - Tab1's map is initialized in `onMounted` (it's the default tab, so it's visible on first load).
  - Tab2's map is initialized in `onIonViewDidEnter` (it may be hidden when `onMounted` fires).
  - Both tabs call `map.resize()` on `onIonViewDidEnter` to recalculate canvas dimensions.
- **Route structure:** `/tabs/tab1`, `/tabs/tab2`, `/tabs/tab3` — all children of the `TabsPage` shell.

### 4.6 Spotify Service (`services/spotify.ts`)

Simple fetch wrapper for the Spotify Web API `/search` endpoint:
- Extracts the Spotify provider token from the Supabase auth session.
- Searches for tracks matching a query string, returns up to 10 results.
- On 401 → throws `SPOTIFY_AUTH_EXPIRED` (caught by `Searchbar.vue` which forces re-login).

### 4.7 Supabase Backend

**Database tables:**
- `seeds` — Main table. Columns: `id` (uuid), `user_id`, `spotify_track_id`, `track_name`, `artist_name`, `album_art_url`, `message`, `location` (PostGIS geography), `created_at`, `expires_at` (default: `now() + 7 days`).
- `collections` — Links users to collected seeds. Columns: `id` (uuid), `user_id`, `seed_id`, `created_at`. Has `UNIQUE(user_id, seed_id)` constraint. RLS: users can only read/insert their own rows.

**RPC functions:**
- `nearby_seeds(lat, long, radius_meters)` — Server-side PostGIS query. Returns seeds within radius that haven't expired (`expires_at > now()`). Includes `message`, `pick_ups` (COUNT of collections via LEFT JOIN), `created_at`, and `expires_at`.

**Auth:** Supabase handles Spotify OAuth. The redirect URL is `http://localhost:3000/login` (dev only — will need updating for production).

---

## 5. User Flows

### 5.1 Login
1. User opens app → router guard checks auth → redirected to `/login`.
2. User taps "Sign in with Spotify" → `authStore.signInWithSpotify()` → Supabase OAuth redirect.
3. Spotify authorizes → callback to `/login` → router guard sees active session → redirect to `/tabs/tab1`.

### 5.2 Explore Map (Tab 1)
1. Map initializes, GPS tracking starts, camera centers on user.
2. `loadNearbySeeds(true)` fetches seeds within 200m.
3. Seeds render as clustered markers. Individual seeds show album art.
4. User walks around → `userLocation` updates → watcher calls `loadNearbySeeds()` → seeds refresh if moved >200m.
5. Tapping a seed opens `SeedInfoModal` with track details, message, pick-up count, time since dropped, expiration countdown, and "Collect Seed" button.
6. **Auto-collect:** Seeds within 25m are automatically collected. A green toast confirms each pickup.
7. Dragging the map disables auto-tracking. Tapping the locate button re-centers.

### 5.3 Drop a Seed (Tab 1)
1. User taps the search bar → types a song name.
2. `searchTracks()` calls Spotify API → results appear in `BaseItemList` dropdown.
3. User taps a track → `DropSeedModal` opens with album art, track info, and a message field.
4. User taps "Plant Seed Here" → `seedStore.dropSeed()` inserts into Supabase at current GPS + random ~5m offset.
5. Seed immediately appears on the map.

### 5.4 Garden View (Tab 2)
1. User navigates to Tab 2.
2. `onIonViewDidEnter` initializes the garden map (separate Mapbox instance, zoom 13).
3. `fetchGardenSeeds()` loads seeds dropped by the user and seeds collected by the user.
4. Seeds plotted as markers on the map (blue border = dropped, green = collected).
5. Bottom panel shows a segmented list — "Seeds Dropped" / "Seeds Collected".
6. Tapping a seed in the list flies the map to its location.

### 5.5 Dev Simulation (Tab 1)
1. Developer clicks the flask button → `startSimulation()`.
2. App picks a random point ~400m away and moves the blue dot toward it at car speed.
3. `userLocation` updates trigger nearby seed re-fetches — tests the discovery radius logic.
4. Clicking the locate button stops simulation and snaps back to real GPS.

---

## 6. Current State (What Works Today)

- [x] Spotify OAuth login/logout
- [x] Exploration map with user location tracking (blue pulsing dot)
- [x] Search Spotify tracks from the map
- [x] Drop seeds at current location with a message
- [x] Nearby seed discovery (200m radius, PostGIS RPC)
- [x] Seed markers with album art, clustering at zoom-out
- [x] Tap seed → info modal (track name, artist, message, pick-up count, expiration)
- [x] Manual seed collection (tap "Collect Seed" in modal)
- [x] Auto-collect seeds within 25m (premium-gatable)
- [x] Garden view (Tab 2) — list of dropped + collected seeds with map
- [x] Real profile stats (seeds dropped, collected, total pickups on your seeds)
- [x] Seed expiration (7 days default, filtered server-side, countdown in UI)
- [x] Dev simulation mode (flask button, random driving path)
- [x] Location fallback chain (Capacitor → browser → default)
- [x] Auth route guards

## 7. What's Not Built Yet

- [ ] **Tab 3** — Placeholder. Intended for stats/profile/feed.
- [ ] **Push notifications / background location** — App only tracks location while active.
- [ ] **Playlist generation** — Turn collected seeds into a Spotify playlist.
- [ ] **Seed growth phases** — Visual evolution of seeds based on pick-up count.
- [ ] **Design system** — Ionic default styling mostly untouched. Need dark/sleek custom theme.
- [ ] **Production deploy** — OAuth redirect is localhost, no CI/CD, no app store builds.

---

## 8. Feature Roadmap (Ideas)

### Short-term (Core)
1. ~~**Seed collection system**~~ ✅ Done — `collections` table, collect button, auto-collect within 25m, real-time pickup counting.
2. ~~**Seed expiration**~~ ✅ Done — 7-day default, filtered server-side in `nearby_seeds`, countdown in SeedInfoModal, red highlight when <24h left.
3. ~~**Profile stats**~~ ✅ Done — Real counts for seeds dropped, collected, and total pickups on your seeds.
4. **Design overhaul** — Dark, sleek, professional look with sharp borders. Custom Ionic theme variables. Consistent color palette (Spotify green `#1DB954`, dark background `#121212`).
5. **Statistics tab (Tab 3)** — Seeds dropped, seeds collected, total distance walked, unique artists discovered, most popular seed you dropped.

### Medium-term (Engagement)
5. **Seed growth/blossoming** — Seeds start as seedlings. After X pickups, they grow into plants, then trees. Visual phases on the map marker.
6. **Filtering** — Only show/collect seeds matching a genre, mood, or artist filter.
7. **"Popular Near You" playlists** — Aggregate which seeds get collected most in a neighborhood.
8. **Weekly playlist** — Auto-generate a Spotify playlist from this week's collected seeds. Refreshed every week.
9. **Notifications** — "Someone collected your seed!" / "5 new seeds near you!"

### Long-term (Growth & Monetization)
10. **Artist paid promotions** — Sponsored seeds placed by artists/labels. Could appear as special markers.
11. **Social feed** — Users post about seeds they've found, share stories. Like Facebook but location+music focused.
12. **Freemium tiers:**
    - Free: Basic drop/collect, limited seeds per day, standard expiration.
    - Premium: Unlimited seeds, longer expiration, advanced stats, no ads, custom seed appearances.
13. **Ad integration** — Non-intrusive ads (e.g., between list items in Tab2, or sponsored "discover" cards).
14. **Idle/background mode** — Background location tracking that auto-collects seeds you walk past, even when the app isn't in the foreground.

---

## 9. Design Direction

**Goal:** Dark, sleek, professional. Think Spotify's aesthetic meets a premium mapping app.

**Current state:** Mostly Ionic defaults with some Tailwind utility classes. The `variables.css` file is nearly empty.

**Key design tokens to establish:**
- **Background:** `#121212` (Spotify dark) / `#181818` (card surfaces)
- **Accent:** `#1DB954` (Spotify green — used for collect actions, growth, success states)
- **Secondary:** `#007AFF` (iOS blue — used for user location, dropped-by-you indicators)
- **Text:** `#FFFFFF` primary, `#B3B3B3` secondary, `#535353` tertiary
- **Borders:** Sharp, 2px, minimal radius (2-4px) — not rounded/bubbly
- **Cards/panels:** `#282828` with subtle `border: 1px solid #333`
- **Typography:** Clean sans-serif, bold headers, medium body

**Ionic customization approach:** Override CSS custom properties (`--ion-color-primary`, `--ion-background-color`, etc.) in `variables.css`. For deeper component styling, use `::part()` selectors or `:deep()` in scoped styles.

---

## 10. Money Model

**Phase 1 — Build the userbase (current):**
- Completely free. Focus on making the core loop (drop → discover → collect) addictive and fun.
- No ads, no paywalls.

**Phase 2 — Freemium:**
- Free tier stays generous. Premium adds convenience and expression:
  - More seeds per day
  - Longer seed expiration
  - Custom seed appearances (skins/themes)
  - Advanced statistics and heatmaps
  - Priority placement in "Popular Near You"
  - Background/idle collection mode
- Pricing TBD. Must feel worth it, not a cash grab.

**Phase 3 — Artist promotions:**
- Artists/labels pay to place sponsored seeds in high-traffic areas.
- Clearly marked as sponsored. Users opt into seeing them.
- Revenue share model TBD.

**Phase 4 — Ads (maybe):**
- Only if user base is large enough. Non-intrusive placements.
- Premium users never see ads.

---

## 11. Environment & Running the App

**Prerequisites:** Node.js, npm

**Environment variables** (`.env`):
```
VITE_SUPABASE_URL=<supabase project url>
VITE_SUPABASE_ANON_KEY=<supabase anon key>
VITE_MAPBOX_TOKEN=<mapbox access token>
```

**Commands:**
```bash
cd sound-seed
npm install
npm run dev        # Starts Vite dev server on port 3000
npm run build      # Type-check + production build
npm run test:unit  # Vitest
npm run test:e2e   # Cypress
npm run lint       # ESLint
```

**Dev server:** `http://localhost:3000` — Supabase OAuth redirects here.

**Test data:** `seed_data.sql` creates 4 fake users and ~10 seeds across Toronto (downtown, North York, Scarborough, Mississauga). Run against your Supabase SQL editor.

---

## 12. Known Gotchas & Technical Debt

1. **Spotify token expiry** — No silent refresh. User gets force-logged-out on 401. Supabase doesn't support Spotify token refresh natively.
2. **`collections` table missing** — The `collectSeed` action is a no-op. Seed collection is the #1 missing feature.
3. **Duplicate `parseLocation`** — Both `seeds.ts` and `Tab2Page.vue` have their own location parsing. Should be a shared utility.
4. **`createSeedMarkerElement` unused** — Dead code in `seeds.ts` (marker creation is now handled by `MapSeedMarker.vue`).
5. **`CollectedSeedsSheet.vue` unused** — Was the old Tab2 modal approach. Tab2 now has an inline panel. Can be deleted.
6. **No error boundaries** — Supabase/Spotify failures show `console.error` but no user-facing error states beyond the toast on auth expiry.
7. **Map store is singleton** — Only one exploration map can exist. Tab2 uses its own local Mapbox instance to avoid conflicts.
8. **Default location hardcoded** — Falls back to Toronto (AURA Condos) if GPS fails. Fine for Toronto-based testing, but needs to be smarter for global users.
9. **`ProfileAvatar.vue` unused** — Its functionality was merged into `Searchbar.vue`. Can be deleted.
10. **Simulation speed hardcoded** — `startSimulation()` uses 40 km/h. Could be configurable for different test scenarios.