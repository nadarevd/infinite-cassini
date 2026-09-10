# Meadow — landing page

The marketing site for **Meadow**, the iOS app in [`../Meadow`](../Meadow).
Nuxt 4, static output, deployed to Cloudflare Pages.

**This is scaffolding only.** The directory structure, config and the facts
below are settled. Nothing is designed or built — no pages, no components, no
copy. That is the next job.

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
coordinate; somebody else has to physically be within **200 metres** to see it,
hear it and take it.

Full detail in [`../app-explanation.md`](../app-explanation.md). Read it — it is
current and it will stop you writing copy that describes a different product.

### 3. Things that are not true and must never appear in copy

- **Not full songs.** Meadow plays **30-second previews**. This is a licensing
  reality, not a limitation waiting to be fixed. Never imply otherwise.
- **Not on Android.** iOS only, and there is no plan.
- **Not browsable remotely.** You cannot see seeds you are not standing near.
  That constraint *is* the product — do not soften it into "discover music
  anywhere".
- **No App Store link yet.** The app has not been submitted. There is no
  `app-id`, so the Smart App Banner in `nuxt.config.ts` stays commented out and
  any "Download" button needs a waitlist or an email capture instead.

### 4. Positioning

The line the app's own paywall uses, and the spine of the pitch:

> **Collecting is free forever. Meadow+ is for the people who leave the songs.**

Meadow+ is $3.99/month or $24.99/year, with **$0.99 for the first month** on the
monthly plan. Five things: unlimited planting, 30-day seeds instead of 7,
Apple Music playlist export, full stats history, and cosmetic markers.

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

`app.vue` is deliberately absent: without one, Nuxt renders `<NuxtPage />` by
default, so `app/pages/index.vue` is enough to start. Add `app/app.vue` only
when you need a persistent shell around every page.

Empty directories carry a `.gitkeep` so the layout survives a clone. Delete
those as real files land.

---

## Getting started

```bash
cd Web
npm install      # dependency versions in package.json are unverified — see below
npm run dev
```

**The versions in `package.json` were written, not installed.** `nuxt ^4.0.0`
and the rest are plausible ranges, not resolved ones. Run `npm install` and
correct anything that does not resolve before trusting them.

Same caveat on `tsconfig.json`: it uses Nuxt 4's project-reference shape, but
`nuxt prepare` is what actually writes the configs into `.nuxt`. If the
reference paths there disagree with what it generates, **it is right and this
file is wrong** — take what it writes.

## Deploying

**Cloudflare Pages**, not the Mac mini. Free, global CDN, push-to-deploy — and
the thing that markets the app should not depend on a home server being up. The
Cloudflare account already holds the `plantasong.com` zone and the tunnel.

Build command `npm run generate`, output directory `dist`.

Resolve the apex collision in §1 first.
