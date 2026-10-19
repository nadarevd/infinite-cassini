# Metadata audit for the 0.3.2 submission

Done 19 October 2026 on `build/0.3.2-review-submission`. Compares what Meadow
says about itself (App Store listing draft, screenshot plan, plantasong.com,
scheduled X posts) with what the build does, against Guidelines 2.1, 2.2,
2.3.1(a), 2.3.3, 2.3.4, 4.2 and 5.2.1. Source of truth for claims:
`docs/marketing/facts.md` and the code it cites.

Severity: **Blocker** (likely rejection), **High** (plausible rejection or a
false claim in public), **Medium** (fix before release), **Low**.

---

## 1. URLs (H4)

Checked with `curl` from this laptop on 19 Oct 2026. No block page and no
hang; Zscaler did not interfere.

| URL | Result | Use |
|---|---|---|
| `https://plantasong.com/*` | 308 to `https://www.plantasong.com/*` | Every App Store Connect URL may use either host |
| `https://www.plantasong.com/` | 200, "Meadow: Songs left in real places" | Marketing URL |
| `https://www.plantasong.com/privacy` | 200, names `support@plantasong.com` | Privacy Policy URL |
| `https://www.plantasong.com/resources` | 200, "Resources & support", `support@plantasong.com`, links to privacy and terms | Support URL |
| `https://www.plantasong.com/terms` | 200 | Terms (also needed on the paywall, 3.1.2) |
| `/pricing`, `/beta`, `/demo`, `/product`, `/examples`, `/signup` | 200 each | |
| `https://www.plantasong.com/meadow-plus-beta` | **404** | Linked from the app ("Read the promise") |
| `https://www.plantasong.com/support` | 404 | Not used anywhere; use `/resources` |

`support@plantasong.com` was not mail-tested (sending mail from this laptop is
out of scope). **Owner:** send one test mail to it before submitting.

**Fixed here:** `Web/nuxt.config.ts` now redirects `/meadow-plus-beta` to
`/terms#meadow-plus` (the live terms section "Meadow+ and early testers",
which carries the exact promise). Live only after the owner deploys Web.

---

## 2. Findings

### Blockers

| # | Where | Problem | Guideline | Action |
|---|---|---|---|---|
| B1 | App: "Read the promise" in Settings > Membership > Meadow+ | Opens a 404 | 2.1 | Redirect added in this branch; owner deploys Web. Or publish `docs/marketing/meadow-plus-beta-terms.md` as its own page |
| B2 | App: `Views/Plus/PlusSettingsView.swift` footer "You joined during the beta, ..." | The word "beta" in a store build | 2.2 | App lane: "You joined before paid launch, so you keep Meadow+ for as long as Meadow offers it." |
| B3 | App: `AppModel+Activation.swift` toast "A newer Meadow is ready in TestFlight." with an `itms-beta://` button | A store build that points users to TestFlight; driven by server `latest_app_version()` | 2.2, 2.3.1 | App lane: suppress outside TestFlight. Lane A: list it as a server switch. Owner: never set `latest_version` above the version in review |
| B4 | `Meadow/docs/APP-STORE.md` description (September draft) | "Your seed stays there for a week": false (30 days now; 5 days free after paid launch) | 2.3.1(a) | **Fixed here**: lifetime stated without a number |
| B5 | `APP-STORE.md` section 7, old review notes | Said "no in-app purchases"; would be false for a paid build; no server-switch disclosure | 2.1, 2.3.1(a) | **Fixed here**: superseded by `review-notes.md` |
| B6 | Demo account | Any account made today is Founding, so a reviewer cannot reach the paywall in a paid build; sandbox purchases are refused unless allowlisted | 2.1, 3.1.1 | `demo-account.md` section 4 |

### High

| # | Where | Problem | Action |
|---|---|---|---|
| H1 | `APP-STORE.md` description "With Apple Music, save your finds straight to a playlist" | Export is a Meadow+ feature (Founding today). A free reviewer account in a paid build would not have it. Also facts X11 | **Fixed here**: replaced with "Open any song in Apple Music" |
| H2 | `APP-STORE.md` "Five quests a week" | Out of date: daily and weekly quests, XP, levels to 50 (facts F13) | **Fixed here** |
| H3 | `APP-STORE.md` closing line "Meadow is free, with nothing to buy" | True only if `paidLaunch = false` | **Fixed here**: two variants, with auto-renew disclosure and terms and privacy links for the paid one (3.1.2) |
| H4 | `Web/app/pages/pricing.vue` FAQ "Members who joined during the beta keep Meadow+ without paying." | Paraphrase of the Meadow+ promise (facts F25 demands the exact wording) | **Fixed here**: exact wording |
| H5 | `Web/app/pages/pricing.vue` "free seeds last 5 days" and footer "Free seeds last 5 days" | Present tense; no free tier exists before paid launch (facts F29 says "after paid launch") | **Fixed here** in `pricing.vue` and `MeadowFooter.vue` |
| H6 | Scheduled X post 2026-11-03 (`x-buffer-30-days`, scheduled in Buffer; removed from the repo queue in a784bdb) | "a seed lasts 5 days on a free account and 30 with Meadow+" in present tense. True only if paid launch has happened by 3 Nov | Owner: check in Buffer; add "after paid launch" if launch slips |
| H7 | Every scheduled X/LinkedIn post through early November (19 of the X posts mention beta or TestFlight; links go to the TestFlight invite) | Accurate today. After App Store release they point people to TestFlight, and a reviewer comparing ads to the listing sees "beta" | Owner: on release day, pause or edit the remaining posts in X and Buffer to the App Store link |
| H8 | Website overall: "Join the beta", "not on the App Store", TestFlight buttons (`/`, `/beta`, `/signup`, `/resources`, `/pricing`, footer, `homeFaq.ts`) | True today, and must stay until release (facts X5). It becomes false the day the app is live | Owner on release day: set `APP_STORE_RELEASED = true` and the real id in `Web/app/utils/appStore.ts`, and rewrite the beta FAQ answers. Not done here, because claiming the App Store now would be false |
| H9 | `/terms` section "A beta on TestFlight" | Terms that describe a TestFlight beta govern a store app after release | Owner (legal): update terms at release |

### Medium

| # | Where | Problem | Action |
|---|---|---|---|
| M1 | Website album covers: `Web/public/images/albums/*.webp` (18 covers, the home page song ring) and `Web/public/images/*.webp` (sos, pinkwhite, thankmelater and others) | Real, copyrighted album art used as website decoration, not inside a working Apple Music link. Apple's artwork terms allow display when promoting the content with a link to the store; a decorative ring is weaker ground. Some covers show artists' faces (likeness) | Owner decision. Safer: replace with the app's own marker art or covers that link to Apple Music. Not changed here because it is a design decision |
| M2 | Screenshots plan, `APP-STORE.md` section 8 | Real album art in store screenshots is how the app looks and is normal, but avoid artist-face covers as the hero and any cropping of art into captions | **Rules added here** to section 8 |
| M3 | App: video in posts (WHAT-MEADOW-DOES 14) | Picked video stored as a still, never plays | App lane: hide video or make it play (2.1) |
| M4 | App: quest rewards (WHAT-MEADOW-DOES 14) | Quest text names a reward; may not be granted (sheepjet 030 may have fixed it) | App lane: verify on the build (2.3.1) |
| M5 | `APP-STORE.md` App Privacy | A paid build must declare Purchase History; sign-up answer and invite codes may need a line | **Note added**; privacy lane decides |
| M6 | `APP-STORE.md` DSA trader status | "Not a trader" is hard to defend once subscriptions are sold | **Note added**; owner decides |
| M7 | Page titles on the site use " — Meadow" (em dash), for example "Join the beta — Meadow" | House style says no em dashes | Not changed: site-wide pattern in every page's `useMeadowSeo`; one pass later |

### Low

| # | Where | Problem |
|---|---|---|
| L1 | `sheepjet/services/meadow/scripts/review-seeds.sql` header | Says 200 m and 7 days; SQL is fine (sheepjet is read-only for this lane) |
| L2 | `APP-STORE.md` section 6 | Quotes 150 m and 80 m from September; flagged inline, plan moved to `demo-account.md` |
| L3 | `Meadow/docs/FEATURES.md` | Last verified 7 Sept; stale on push, mystery funnel, full songs (facts.md says so). Do not use it for listing copy |

---

## 3. Checked and fine

- **Prices agree everywhere they appear**: `PRICING.md`, `pricing.vue` (FAQ and
  `PricingSheet.vue`: $4.99 monthly, $35.99 yearly, 1 week free, Save 40%),
  `SHIPPING.md`, and the paid variant of the listing. App Store Connect must
  match (owner sets the products).
- **Full songs**: website (`resources.vue`, `homeFaq.ts`) and listing say 30
  second previews and "open in Apple Music". Matches `PreviewPlayer.swift`.
- **Radii**: website and listing use 500 m and 50 m (`GameRules`). Web demo
  uses the same (`demoWorld.ts`).
- **No "forever", "lifetime" or "free for life"** in listing copy or user
  facing site copy. (`demoWorld.ts` and `DemoPlantSheet.vue` use "Lifetime"
  as a label for a seed's time on the map, which is fine.)
- **Apple marks**: no Apple logos; "Apple Music" in plain text.
- **Android, iPad**: not claimed.
- **4.2 minimum functionality**: native map, location discovery, planting,
  social feed, quests, push. Not a web wrapper. No risk seen.
- **Listing name, subtitle, promotional text, keywords**: accurate. No
  competitor or celebrity names in keywords.
- **Support URL content**: `/resources` has a contact email, privacy, terms and
  FAQ, which is what 1.5 asks for.
- **Developer-only switches** (`FeatureFlags.simulateWalk`, `backendSwitch`,
  `developerTools`, onboarding v3) are off in Release builds by code. Nothing
  for a reviewer to find.

---

## 4. Changes made in this branch

| File | Change |
|---|---|
| `Meadow/docs/APP-STORE.md` | Description (seed lifetime, export, quests, closing line with two variants), price field, App Privacy and DSA notes for a paid build, screenshot rules, pointers to the new review-readiness docs, em dashes removed |
| `Web/app/pages/pricing.vue` | Exact Meadow+ promise; "after paid launch" on the 5-day line |
| `Web/app/components/MeadowFooter.vue` | "Seeds planted in the beta last 30 days. After paid launch, free seeds last 5." |
| `Web/nuxt.config.ts` | Redirect `/meadow-plus-beta` to `/terms#meadow-plus` |
| `docs/review-readiness/*.md` | New: review notes, demo account plan, this audit |

Nothing was deployed and nothing was pushed.
