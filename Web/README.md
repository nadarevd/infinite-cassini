# Meadow — landing page

The marketing site for **Meadow**, the iOS app in [`../Meadow`](../Meadow).
Nuxt 4, static output, deployed to Cloudflare Pages.

The homepage is implemented in `app/pages/index.vue`. `DiscoveryHero.vue` sets
the app's welcome line ("Every song has a place.") and its white and black
buttons over the illustrated meadow video, then stands three real app screens
in the meadow with seed markers (`home/HomeSeedPin.vue`), a Liquid Glass toast
and the auto-collect Lock Screen card (`home/HomeLiveActivity.vue`, drawn to
the Figma frame "A · Collecting dark" on Meadow/External). The video loops
muted without native controls; an accessible pause/play button is provided,
and reduced motion keeps the still. The compact homepage navigation is fixed;
other routes use a sticky header. Product, Features, Resources, Examples,
Pricing, Login, and Sign Up each have their own Nuxt page. `app/app.vue` wraps
routes in the shared `MeadowSite` header and footer. Type is SF Pro on Apple
devices and self-hosted Inter elsewhere; icons use Lucide's Vue package.
`public/meadow-logo.svg` is copied unchanged from the Swift app's
`MeadowLogo.imageset` and displayed in dark ink using CSS.

Colours and buttons come from the app (`Meadow/Design/DesignSystem.swift`, the
Figma "Meadow Colors" variables): `--accent` #34C759 fills, `--primary`
#1E8E4E for green type, `--on-accent` #06210F on green, and `.button-app` for
the app's 52pt, 20pt-corner actions.

The homepage continues into `HomeSections.vue`: how it works
(`home/HomeHowItWorks.vue`, the 500 m and 50 m rules from `GameRules`), the
perspective song carousel, the "Music with an address" bento
(`home/HomeWhyMeadow.vue`, with the app's own photographs, quest rank badges
and marker skins), the Discord band and FAQs.

App screens live in `public/images/app/phone-*.webp`: simulator captures of the
demo world (`MEADOW_AUTOPILOT` scenes, dark appearance, 9:41 status bar)
composited under the iPhone 16 Pro frame from the Figma iOS page, whose
opening is exactly 1206×2622 at (72, 69) in the 1350×2760 frame. Recapture
them when the app's look changes. `home/HomePhone.vue` serves the 480 and 960
widths.

`SongCarousel.vue` uses bundled album artwork and fictional Toronto seed
activity. Likes only change local example state. Arrow controls, keyboard
arrows, and horizontal swipes navigate the cards. Automatic rotation pauses
offscreen, on hover/focus, and in hidden tabs; reduced motion starts paused and
disables transitions.

Navigation no longer exposes login/signup buttons. Acquisition CTAs use
`AppStoreLink.vue` (text and button links) and `AppStoreBadge.vue` (Apple's
official badge, unmodified), which open the App Store listing set in
`app/utils/appStore.ts`. Meadow has been on the App Store since 15 December
2026. The same app id feeds the Smart App Banner meta tag in `nuxt.config.ts`.
`/download` is the public download page. `/beta` is a permanent redirect to it
(`routeRules` in `nuxt.config.ts`), so old links and scheduled posts keep working.

Product copy follows `Meadow/docs/FEATURES.md`, `PRICING.md`, and `SHIPPING.md`,
but `GameRules` in `Meadow/Models/Seed.swift` wins where they disagree. As of
0.3.0: seeds show as mysteries within 500 m and reveal for good, and can be
collected, within 50 m; the weekly planting limit is switched off. The
homepage follows these; Product, Resources, Pricing and the web demo still use
the older 150/80/50 m and ten-a-week rules. Older
native README claims about auth and subscriptions are stale. Do not market
production notifications as an available feature.

Early-access requests open the visitor's email app addressed to
**support@plantasong.com**. This site does not store email addresses or provide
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
coordinate; somebody else sees a mystery seed within **500 metres**, and
learns the song and can take it within **50 metres** (0.3.0).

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

Meadow+ is $4.99/month, or $35.99/year (Save 40%) with a 1-week free trial,
from paid launch (planned around 31 October 2026). Free seeds last 5 days and
free accounts plant 3 a day within 10 a week; Meadow+ adds unlimited planting,
30-day seeds, background auto-plant, Month/6M/Year stats, Apple Music playlist
export, "Part of Meadow+" marker skins and the + badge. See
`Meadow/docs/PRICING.md` and `docs/marketing/facts.md`.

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
**support@plantasong.com**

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
