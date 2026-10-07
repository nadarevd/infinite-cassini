# Meadow — landing page

The marketing site for **Meadow**, the iOS app in [`../Meadow`](../Meadow).
Nuxt 4, static output, deployed to Cloudflare Pages.

The homepage is implemented in `app/pages/index.vue`, with `DiscoveryHero.vue`
providing the supplied illustrated meadow background video, the Meadow wordmark,
and a launch CTA. Hero markers and the little-garden strip have been removed.
The video loops muted without native controls; an accessible pause/play button
is provided. Reduced motion starts with a locally extracted matching poster
(`public/images/meadow-video-poster.jpg`) instead of downloading the video.
The compact homepage navigation is fixed; other routes use a sticky header.
The globe video remains on Product and Examples, not the homepage.
Product, Features, Resources, Examples, Pricing, Login, and Sign Up each have
their own Nuxt page. `app/app.vue` wraps routes in the shared `MeadowSite`
header and footer. Inter is self-hosted through Fontsource; icons use Lucide's
Vue package. `public/meadow-logo.svg` is copied unchanged from the Swift app's
`MeadowLogo.imageset` and displayed in dark ink using CSS.

The homepage continues into `HomeSections.vue`: a perspective song carousel,
planting and garden sections, monthly/yearly pricing, and FAQs. `SongCarousel.vue`
uses bundled album artwork and fictional Toronto seed activity. Likes only change
local example state. Arrow controls, keyboard arrows, and horizontal swipes navigate
the cards. Automatic rotation pauses offscreen, on hover/focus, and in hidden tabs;
reduced motion starts paused and disables transitions. Carousel colors inherit
`--background`, `--foreground`, `--muted-foreground`, `--border`, and `--primary`
so a future theme toggle can update the same tokens.

Navigation no longer exposes login/signup buttons. Acquisition CTAs use
`AppStoreLink.vue`, which currently opens the public TestFlight beta
(`TESTFLIGHT_URL`) in a new tab. At App Store launch, replace `APP_STORE_URL` in `app/utils/appStore.ts` with the
real listing before launch. The current `id0000000000` URL is intentionally a
placeholder and does not resolve to Meadow.

Product copy follows `Meadow/docs/FEATURES.md`, `PRICING.md`, and `SHIPPING.md`,
with discovery (150 m), reveal (80 m), collection (50 m), and free planting
(10/week) checked against `GameRules` in `Meadow/Models/Seed.swift`. Older
native README claims about auth and subscriptions are stale. Do not market
production notifications as an available feature.

Early-access requests open the visitor's email app addressed to
**admin@plantasong.com**. This site does not store email addresses or provide
web authentication. Login directs visitors to the iOS app.

---

## Read this before writing anything

### 1. There is a routing collision at the apex, and it will break the app

`plantasong.com` **currently points at the Mac mini**, through a Cloudflare
Tunnel to the auth service on port 3311. Three paths are live and the iOS app
depends on them:

| Path | Serves | Who needs it |
|---|---|---|
| `/terms` | Terms of Use | App Store review — Guideline 3.1.2 |
| `/privacy` | Privacy Policy | App Store review |
| `/reset` | Password-reset form | **every user who forgets their password** |

`/reset` posts a token to Better Auth. It **cannot** be a static page and it
**cannot** move to this site.

So publishing this site at the apex without resolving that **breaks password
reset and the App Store legal links.** Two ways out:

- **Move the API off the apex** (recommended). Point the tunnel at
  `auth.plantasong.com`, update `PUBLIC_WEB_URL` on the server and
  `APIConfig.webURL` in the app, then the apex is free.
- **Or** put this site on `www.` and leave the apex alone.

Decide this before the first deploy, not after.

### 2. What the app actually is

A song, left in a real place, found by walking there. You plant a track at a
coordinate; somebody else sees an unopened seed within **150 metres**, learns
the song within **80 metres**, and can take it within **50 metres**.

Full detail in [`../app-explanation.md`](../app-explanation.md). Read it — it is
current and it will stop you writing copy that describes a different product.

### 3. Things that are not true and must never appear in copy

- **Not full songs.** Meadow plays **30-second previews**. This is a licensing
  reality, not a limitation waiting to be fixed. Never imply otherwise.
- **Not on Android.** iOS only, and there is no plan.
- **Not browsable remotely.** You cannot see seeds you are not standing near.
  That constraint *is* the product — do not soften it into "discover music
  anywhere".
- **No real App Store listing yet.** CTAs temporarily use an explicitly requested
  placeholder URL. Replace it before launch. The Smart App Banner in
  `nuxt.config.ts` stays commented out until a real app ID is available.

### 4. Positioning

The line the app's own paywall uses, and the spine of the pitch:

> **Collecting is free forever. Meadow+ is for the people who leave the songs.**

Meadow+ is $3.99/month or $24.99/year, with **$0.99 for the first month** on the
monthly plan. Five things: unlimited planting, 30-day seeds instead of 7,
Apple Music playlist export, full stats history, and cosmetic markers. Export
and markers are not working in the current build (FEATURES.md sections 10 and
16), so the pricing page labels them "soon".

One strategic note that should shape the whole site: **Meadow is worthless
without local density.** A visitor who installs it somewhere with no seeds sees
an empty map and leaves. Copy that drives scattered global signups is worse
than copy that drives fifty people in one neighbourhood.

---

## Brand

Taken from the app's own design system, not invented here
(`../Meadow/Meadow/Design/DesignSystem.swift` and `Theme.swift`):

| Token | Light | Dark |
|---|---|---|
| Accent | `#34C759` | `#3FD968` |
| Meadow green (brand) | `#42C77A` | — |
| Hero green (deep) | `#009E28` | — |
| Paper (background) | `#FCFAF6` | `#0B0F0C` |
| Ink (text) | `#0E130F` | `#F6F8F5` |

The app is a warm off-white in light mode and a near-black with a green cast in
dark. It ships a wordmark and a glyph — the mark is a music note *and* a leaf —
in `../Meadow/Meadow/Assets.xcassets`. Reuse them; do not redraw them.

Support address, already published in the app and the legal pages:
**admin@plantasong.com**

---

## Structure

Nuxt 4 convention, which moved application source into `app/`:

```
Web/
├── app/                 everything that runs in the browser
│   ├── assets/css/      styles processed by the bundler
│   ├── components/      auto-imported
│   ├── composables/     auto-imported
│   ├── layouts/
│   ├── middleware/
│   ├── pages/           file-based routing
│   ├── plugins/
│   └── utils/           auto-imported
├── public/              served as-is at the root (favicon, og image, robots)
├── server/              Nitro — API routes and server middleware
├── shared/              types and helpers used by BOTH app and server
├── modules/             local Nuxt modules
└── nuxt.config.ts
```

`app/app.vue` renders `<NuxtPage />` inside the persistent shared site shell.

Empty directories carry a `.gitkeep` so the layout survives a clone. Delete
those as real files land.

---

## Getting started

```bash
cd Web
npm ci
npm run dev
npm run typecheck
npm run generate
```

Dependencies are resolved in `package-lock.json`. `nuxt prepare` generates
the TypeScript project references in `.nuxt` during installation.

## Deploying

**Cloudflare Pages**, not the Mac mini. Free, global CDN, push-to-deploy — and
the thing that markets the app should not depend on a home server being up. The
Cloudflare account already holds the `plantasong.com` zone and the tunnel.

Build command `npm run generate`, output directory `dist`.

Resolve the apex collision in §1 first.
