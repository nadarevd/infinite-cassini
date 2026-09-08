# Shipping Meadow 1.0 with Meadow+

Target: App Store submission within a month. Written 8 September 2026.

Everything below was verified against the running app and the live server, not
recalled. Where something is a rejection risk it cites the guideline.

---

## Read this first

**Meadow will be rejected in its current state, and not because of the
subscription.** Two of the four hard blockers are about the free app.

The subscription itself is close: StoreKit 2 is fully implemented — product ids,
live transaction listener, revoked/expired/billing-retry states, restore,
Apple's manage-subscription sheet, and a yearly saving computed from the real
prices. That is the part usually left half-done, and it is done.

What is not done is everything around it.

### The option worth considering once

**Ship 1.0 free, add Meadow+ in 1.1.** It removes Guideline 3.1.2 from review
entirely, takes the paywall out of scope, and buys time to make the tier honest
rather than shipping a marker-skin bullet that does nothing. The free app still
needs moderation and legal pages either way.

If the plan is to charge at launch, the rest of this document is the path.
Either way, **nothing here is optional except where it says so.**

---

## The four hard blockers

### 1. Legal pages resolve to a corporate SSO login — Guideline 3.1.2

The paywall links `sheepjet.net/meadow/terms` and `/privacy`. Both return
**302 → `sheepjet.cloudflareaccess.com`**. `sheepjet.net` sits behind Cloudflare
Access, so an App Review reviewer who taps Terms of Use gets your Zero Trust
login screen.

This is worse than a 404 — a missing page reads as an oversight, an auth wall
reads as content the reviewer is not permitted to see.

**Fix:** serve both pages from a path with **no Access policy**. The
`sheepjet-home` Nuxt app on port 3300 already has public hostnames; the cleanest
option is a dedicated `meadow.sheepjet.net` tunnel route with no Access app, or
an Access bypass rule for `/meadow/terms` and `/meadow/privacy`.

**Content:** both must genuinely describe Meadow. The privacy policy has to
cover precise location, background location, user-generated content, and account
deletion — because the app does all four. A generic template naming the wrong
data is its own rejection under 5.1.2.

**Done, 8 September.** Both pages are served by the auth service at
`https://meadow-auth.sheepjet.net/terms` and `/privacy` — public, HTTP 200, no
Access policy. Written for Meadow specifically: precise and background location,
UGC, account deletion, and the subscription terms Apple requires. A cleaner
`meadow.sheepjet.net` hostname needs a Cloudflare dashboard change; the app's
URLs are one line to switch when it exists.

### 2. No moderation whatsoever — Guideline 1.2

Verified: **no report, no block, no mute anywhere in the codebase.** The only
match for "block" is a comment fixture string.

Meadow ships posts, replies on seeds, profiles, display names and photo/video
uploads. Guideline 1.2 requires **all four** of:

- a method for filtering objectionable content
- a mechanism for users to report offensive content
- the ability to **block abusive users**
- published contact information so users can reach you

This is the most common rejection for a social app and it is not negotiable.

**Minimum shippable version:**

| Piece | Where |
|---|---|
| `blocks` table + RLS; blocked users' activity filtered from every feed query | server + `PostgRESTBackend` |
| `reports` table (`activity_id` / `user_id`, reason, reporter) | server |
| **Report** and **Block** on the post action menu and on profiles | `ActivityRow`, `PublicProfileView` |
| Report on a seed comment | seed player |
| A published support email in the App Store listing and in Settings → About | listing + `SettingsView` |

Filtering can start as "reported content is hidden from the reporter
immediately and queued for you to review" — Apple wants a mechanism, not an ML
model.

**Effort:** two to three days. **Blocking, and the largest single piece.**

### 3. A reviewer will see an empty map — Guideline 2.1

App Review runs in Cupertino. Meadow shows seeds within 200 m. There will be
none, so the reviewer will see a blank map and conclude the app does not work.

Three mitigations, in order of how much they help:

1. **The interactive tour already exists** and demonstrates the whole loop
   without needing local seeds. Make sure it is reachable *after* onboarding
   too — Settings → "How Meadow works" — and say in App Review Notes that it
   is there.
2. **Seed real content around 1 Infinite Loop / Apple Park** before submitting.
   Twenty plantings by a handful of accounts. This is legitimate: it is your
   own content in a real place.
3. **App Review Notes** explaining the location requirement and naming the tour.
   Include a test account.

**Effort:** an afternoon. **Blocking in practice** — 2.1 rejections cost a
review cycle each.

### 4. No password reset — not a guideline, still a blocker

Verified: nothing in the app for forgotten passwords. Better Auth supports it
server-side; there is no screen.

A user who forgets their password is permanently locked out of a paid
subscription with no self-service recovery. That is a refund and a support
thread per occurrence. Ship a reset screen.

**Effort:** half a day (the endpoint exists; needs the two screens and the
Resend key from #6). **Blocking for a paid app.**

---

## Making Meadow+ honest

### 5. Marker skins are sold and do nothing

Verified again today: `SeedMarkerView` and `ClusterMarkerView` derive their ring
colour from growth stage and collected state. **No renderer reads
`markerSkin`.** It is premium-gated, persisted, and named on the paywall as
"Every marker skin for the seeds you leave behind".

Two honest options:

- **Implement:** add `planter_marker_skin` to the seeds view so a marker can be
  drawn in its planter's colour, and read it in both marker views. ~half a day
  including the migration.
- **Cut:** remove the bullet from `PaywallView.perks`, remove the swatch
  section from Edit Profile, drop `.cosmetic` from `PaywallReason`. ~an hour.

**Recommendation: implement it.** It is the cheapest way to turn a dead bullet
into an identity feature every other user can see, and identity is the part of
this tier that has no substitute.

**Done, 8 September** — implemented. `003_marker_skin.sql` joins the planter's
skin into `nearby_seeds_v2`, resolved live and only while `is_premium` holds, and
`SeedMarkerView` draws it as an *outer* ring so the growth-stage ring underneath
keeps meaning what it meant.

### 5b. Entitlement never leaves the device

Found on a second pass, and it is the largest subscription-specific gap.

`SubscriptionStore` exposes `onEntitlementChange` and calls it on every
transition. **Nothing assigns it.** And `is_premium` — the column in
`001_schema.sql`, exposed by `activity_feed` as `actor_is_premium`, read by
`PostgRESTBackend` — is **never written by any code path.**

So the server believes every account is free, forever. Consequences:

- **`MemberBadge` never appears for anybody.** "The + beside your name" is on
  the paywall, and other people's copies of your profile and posts are drawn
  from the server, which says `is_premium = false`. A subscriber sees their own
  badge only where the app draws from local state. This is a sold perk that
  currently cannot render for the audience it exists for.
- Nothing server-side can know or enforce who is entitled.
- A second device or a reinstall has no path to the badge but a fresh purchase
  check that writes nowhere.

**Fix:** assign `onEntitlementChange` in `AppModel` to a `PATCH /profiles` that
writes `is_premium`, and call it once on launch after `subscriptions.load()`.

The honest version validates the receipt server-side rather than trusting a
client PATCH — but RLS already limits the write to the caller's own row, and
the only thing a forged claim buys is a badge. Ship the PATCH; add App Store
Server Notifications when the tier is worth defending.

**Done, 8 September.** `setPremium` on the backend protocol, wired from
`onEntitlementChange` and reconciled once after `reloadProfile()` at launch.

### 5c. Every other gate is client-side only

The weekly drop limit (`plantsThisWeek`), the stats history range, and the seed
lifetime all live in `AppModel`. Lifetime is the one that persists: the client
computes 7 or 30 days and **sends it to the server**, which stores what it is
told.

Not launch-blocking — the exploit requires a modified client and yields a
longer-lived seed. Worth knowing it is trust, not enforcement. The server-side
fix is one clamp in `plant_seed`, once `is_premium` is actually written.

### 6. The intro offer is not configured the way you want it

`Meadow.storekit` currently has a **3-day free trial on monthly** and a **1-week
free trial on yearly**. The plan is $0.99 for the first month.

Three changes in App Store Connect:

1. Put a **$0.99 / 1 month introductory offer** on
   `com.dnadarevic.Meadow.plus.monthly`.
2. **Remove the intro from yearly.** An introductory offer is once per Apple ID
   *per subscription group* — whichever the user takes first burns the other.
3. Keep $3.99/month and $24.99/year.

Then in the app: the paywall pre-selects **yearly**, which hides the product
carrying the offer. Default to **monthly** and surface yearly in subscription
settings and around day 25.

**Why not the free trial:** three days can contain zero walks anywhere new. A
user can take it, commute to work six times, see nothing, and cancel having
never experienced the product. A paid month covers four weekends.

**Done in the app, 8 September:** `Meadow.storekit` now carries a $0.99
pay-as-you-go first month on monthly and no offer on yearly, the paywall defaults
to monthly, and the button reads "Start for $0.99" rather than "Start free
trial". **Still to do by hand: configure the same offer in App Store Connect.**
The `.storekit` file governs local testing only.

### 7. Rewrite the perk list

Current list promises marker skins (dead) and leads with a limit. Replace with:

```
Plant as often as you want — no weekly limit
Your seeds live 30 days instead of 7, long enough to grow
Export your garden to an Apple Music playlist
Your whole walking history — month, 6 months, a year
Gold, Neon and Vinyl markers, and the + beside your name
```

And add the line the paywall is missing, which is the whole positioning:

> Collecting is free forever. Meadow+ is for the people who leave the songs.

**Done, 8 September.** Includes the positioning line.

### 8. Playlist export depends on the developer membership

It is one of five perks and it needs a paid Apple Developer Program membership
with MusicKit enabled for the bundle id. You need the membership to ship at all,
so this resolves itself — but **verify the export works end to end before the
copy promises it.** If MusicKit is not approved in time, pull the bullet.

*(The Garden's "Export playlist" button was bypassing the paywall entirely.
Fixed today.)*

---

## Production gaps that will bite within a week of launch

Not submission blockers. All of them are "users notice on day two".

| # | Gap | Consequence | Effort |
|---|---|---|---|
| 9 | **Profile photos never leave the device.** `AppModel.media` is hardwired to `LocalProfileMediaStore`; the server nulls file URLs. | Every profile but your own is a placeholder. For a social app this is close to fatal. | 1 day (upload endpoint + swap to `RemoteProfileMediaStore`) |
| 10 | **No notifications in production.** "Your seed was picked up" only fires from the mock's simulated community. | The single most emotionally effective thing the app could do, absent. Needs a `notifications` table + trigger + polling. | 1 day |
| 11 | **Email verification dormant.** `MAIL_FROM` and `RESEND_API_KEY` unset, so `requireEmailVerification` is off. | Anyone can sign up with an address they do not own. Also blocks #4. | 1 hour |
| 12 | **No off-machine backups.** Nightly dump + verified restore exist; everything is on the same SSD as the database. | One disk failure loses every account. | 1 hour once you pick R2 or a drive |
| 13 | **No rate limiting at the edge.** Better Auth's own limits are in place; nothing in front. | Cloudflare WAF rules on the two hostnames, free tier. | 1 hour |
| 14 | **Reply threading does not exist.** The Replies lane says so out loud. | A social tab where you cannot reply to a post. | 2 days |
| 15 | **Cloudflare bot protection is live on the API.** It 403s by user-agent (error 1010 — it blocked `Python-urllib` outright). The iOS UA passes today. | A WAF ruleset update could start blocking the shipped app with no code change. Add a skip rule for both hostnames. | 30 min |

---

## Four weeks

### Week 1 — cannot ship without

- Legal pages live, public, and about Meadow *(#1)*
- Email verification on *(#11)*
- Password reset screens *(#4)*
- Off-machine backups *(#12)*
- Cloudflare WAF skip + rate limits *(#13, #15)*

Every one of these is server or plumbing work with no design decisions in it.
Front-load them.

### Week 2 — moderation

- `blocks` and `reports` tables, RLS, feed filtering *(#2)*
- Report and Block in the post menu and on profiles
- Support email in the listing and in Settings

This is the week that decides whether you submit on time. Do not let it slip
into week 3.

### Week 3 — make the tier true

- Entitlement mirrored to the server, so the badge exists *(#5b)*
- Marker skins render, or the bullet goes *(#5)*
- Intro offer reconfigured, paywall defaults to monthly *(#6)*
- Perk list rewritten *(#7)*
- Playlist export verified end to end *(#8)*
- Profile photo upload *(#9)*
- Seed content around Apple Park; tour reachable from Settings *(#3)*

### Week 4 — submit, then wait

- Privacy nutrition labels matching what the app actually collects
- Screenshots: lead with the map, then the seed player open, then the garden
- App Review Notes: location requirement, the tour, a test account
- **Submit by day 22.** Leave a week for one rejection cycle — assume one.

---

## Explicitly cut from 1.0

Say no to these now so they do not creep back in:

- **Meadow Creator and Meadow Business.** Both need a dense city first.
- **Walk-only exclusives.** The strongest idea in the product and pointless
  without an audience.
- **Notifications as a paid feature.** Get them working free first *(#10)*.
- **The proximity-reveal change** (`docs/PROXIMITY-REVEAL.md`). Right idea,
  wrong month — it changes the core loop and needs real users to tune against.
- **Full-track playback.** Not currently possible: Meadow plays 30-second
  previews, and Apple Music does not change that. Never promise it in copy.

---

## The honest read

The subscription plumbing is the strongest part of this codebase. The blockers
are all in the free app: no moderation, legal pages behind an auth wall, no
password reset, and avatars that never leave the phone.

A month is achievable **if week 1 and week 2 hold.** The risk is not the
paywall; it is spending week 2 on marker skins and arriving at submission with
no way to report a post.
