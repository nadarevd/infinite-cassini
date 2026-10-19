# Meadow — Free and Meadow+

The consumer subscription. Creator and Business are deliberately out of scope
here.

Every feature named below already exists in `docs/FEATURES.md`. Nothing here is
invented, and where something is currently broken this document says so rather
than selling it.

> **Status, 16 October 2026.** Meadow is in public beta. Paid launch is off
> (`BetaMode.paidLaunch` is false; the server's `meadow_paid_launch_date()` is
> null), so limits are off and nothing is sold. Founding and Meadow+ members
> already get Apple Music export, Month/6M/Year stats and the Meadow+ marker
> skins in the beta. Every account created before
> paid launch is a **Founding member** with Meadow+ for as long as Meadow offers
> it. Paid launch is planned for around **31 October 2026**. How and when
> Founding status is assigned after that is **pending an owner decision**.

---

## The one sentence

> **Free is for finding. Meadow+ is for planting.**

Everything else follows from that. Finding songs is never limited, never
counted, never paywalled — not the number you collect, not the distance you
walk, not the garden you build. What costs money is being the person who
*leaves* the songs, and having what you leave last.

That split is honest because it matches the actual cost structure of the
product: a collector consumes almost nothing, and a planter occupies a
coordinate in a city for weeks.

---

## Free — "Meadow"

A complete, unembarrassed product. Somebody could use this for a year and never
feel they were using a demo.

**Finding — no limits, ever**
- Collect **unlimited** songs. No daily cap, no weekly cap, no garden cap.
- Auto-collect while you walk, including while the app is closed.
- The full 500 m discovery radius and the 50 m reveal-and-collect ring — identical to paid.
- All four map looks: Meadow, Standard, Hybrid, Satellite.
- Clustering, the genre filter, the live distance counter, growth stages.

**Your garden — permanent and complete**
- Everything you have ever collected, forever.
- Search across title, artist and album.
- All five sorts and all filters — newest, oldest, A–Z by song, A–Z by artist,
  most picked up, plus growth stage and genre.
- The garden map.

**Planting — a real taste, not a tease** (after paid launch; unlimited in the beta)
- **3 a day, within 10 a week**. The week resets Monday, UTC.
- Foreground auto-plant counts toward the 10, at most 3 a week. No background
  auto-plant.
- Each lives **5 days**.
- A 140-character note on each one.
- Your seeds grow through Sprout → Bloom → Tree as people find them.

**The social half — entirely free**
- Post, reply, repost, like. 500 characters, four attachments.
- Your neighbourhood and city feeds.
- Follow anyone, be followed, full profiles.
- Keyword search across posts, songs and people.
- Your profile: photo, banner, bio, and one song pinned to it.

**Everything else**
- All daily, weekly and milestone quests, their XP, levels, rank badges and earned skins.
- Day and Week walking history.
- Notifications.

That is a genuinely good free app. It should be — the map is worthless without
people on it, and every free user is content for every other user.

---

## Meadow+ — five things, one idea

Deliberately five. A long list reads as padding and converts worse than a short
one that means something.

### 1. Plant as often as you want
No daily or weekly allowance, no counting, no Monday. Auto-plant keeps working
in the background, up to 20 auto-plants a day. *(Free: 3 a day within 10 a
week, foreground auto-plant only.)*

### 2. Your seeds live 30 days instead of 5
The headline feature, and the one that needs explaining because its real value
is second-order: **a 5-day seed rarely survives long enough to be found by ten
people, and ten pickups is what turns a seed into a Tree.** Free seeds are
mostly Sprouts. Paid seeds actually grow. Say that in the copy — it is the
difference between "longer" and "worth it".

### 3. Take your garden with you
Export everything you have collected to a real Apple Music playlist — pick a
window (7 / 30 / 90 days / all time), de-duplicated, into a new playlist or an
existing one. *(Free: your garden lives in Meadow.)*

### 4. Your whole walking history
Month, 6 months and a year of distance, paged back as far as you have walked,
with period-over-period comparison. *(Free: Day and Week.)*

### 5. Meadow+ marker skins and the + beside your name
The "Part of Meadow+" marker skins are owned only by Founding and Meadow+
members, plus a **+** badge on your profile, which you can switch off. There
are no season skins.

---

## Price

| | Price | Notes |
|---|---|---|
| **Monthly** | **$4.99** | `com.dnadarevic.meadow.plus.monthly`, no introductory offer |
| **Yearly** | **$35.99** | `com.dnadarevic.meadow.plus.yearly`, **1-week free trial**. **Save 40%** ($35.99 vs $4.99 × 12 = $59.88) |

Product ids are lowercase. The paywall preselects **yearly**, framed as
**Save 40%**, and the mini paywalls sell yearly. Prices set by the owner on
16 October 2026 (replacing $3.99 / $29.99 from 15 October). The owner may raise
the yearly price later.

### History: the $0.99 first month (not adopted)

An earlier version of this document proposed replacing the free trials (then a
3-day trial on monthly and a 1-week trial on yearly, with yearly at $24.99)
with a **$0.99 first month** on monthly, and preselecting monthly. The argument
was that Meadow's value only appears on walks somewhere new, and three days can
contain none.

**Decision (owner, 15 October 2026):** not adopted. Monthly carries no
introductory offer. Yearly (now $35.99) has a 1-week free trial, and the paywall
leads with yearly. An introductory offer is still once per Apple ID per
subscription group, which is why only one product carries it.

### Sandbox and TestFlight purchases

Sandbox and TestFlight purchases will not grant Meadow+ until public release (a
server flag is being added in sheepjet on `fix/meadow-plus-guards`). App Review
purchases in sandbox, so before submitting the paid build the owner must either
allow sandbox grants or allowlist the review account.

---

## The paywall

Six contextual reasons already exist, each naming what the user was just trying
to do. Keep that; it is the single best thing about the current paywall.

**Perk list — replace the current five with these, in this order:**

```
Plant as often as you want — no daily or weekly limit
Your seeds live 30 days instead of 5, long enough to grow
Auto-plant in the background
Export your garden to an Apple Music playlist
Your whole walking history — month, 6 months, a year
Meadow+ marker skins, and the + beside your name
```

**Headline for the browsing case** — replace "Meadow+ / For the planters who
keep the city singing" with something that says what changes:

> **Plant like you live here.**
> Unlimited seeds that last a month, and a garden you can take with you.

**The reassurance line, which should be on the paywall and is not:**

> Collecting is free forever. Meadow+ is for the people who leave the songs.

That sentence is the whole positioning and it costs nothing to say.

---

## Fix before charging

Historical list from the first draft; several rows have since been resolved
(Terms and Privacy are live on plantasong.com, the server tracks Meadow+). Items
still open from testing on 16 October 2026, being fixed on
`fix/0.3.1-plus-guardrails`: the seed counter and limit card at paid launch, the
player's plant path, the upgrade buttons, and trial-eligibility refresh. Do not
take money until those land.

| # | Problem | Why it blocks | Effort |
|---|---|---|---|
| 1 | *(Superseded: marker skins are not a Meadow+ perk.)* **Marker skins render nowhere.** They are selectable, premium-gated, persisted and sold on the paywall — but no marker view reads them. "How your planted seeds look on everyone's map" is false. | You would be charging for a feature that does not exist. Either make `SeedMarkerView` read the planter's skin, or delete the bullet and the swatches. | S |
| 2 | **The Garden's "Export playlist" button has no premium check**, while the Import sheet's does. | A free user can take a paid feature from another screen. Anyone who notices concludes the paywall is theatre. | XS |
| 3 | **Terms of Use and Privacy Policy do not exist.** The paywall links `sheepjet.net/meadow/terms` and `/privacy`; neither page is live. | **App Store Guideline 3.1.2 rejection.** Not optional. | S |
| 4 | `is_premium` has no column on the server, so the **+ badge can never appear** on a real profile. | You would be selling a badge nobody else can see. | S |
| 5 | Playlist export needs a **paid Apple Developer membership** and MusicKit enabled. | It is one of the five perks and it is currently dormant. You need the membership to ship at all, so this resolves itself — but confirm it before the copy promises it. | — |
| 6 | *(Resolved: quests grant XP on the server; the timed skins and bonus drops are gone.)* Levels 3, 8, 18 and 25 still map to Meadow+ skins a free user cannot see; see `docs/review-readiness/quest-rewards.md`. | A reward that never arrives breaks trust. | S |

---

## Rejected, and why

**A limit on how many songs you can collect.** Raised, considered, rejected.
Collecting *is* the reward for walking — it is the moment the product delivers.
Capping it punishes the exact behaviour the whole app exists to produce, and
because seeds expire, a collect you were not allowed to make is gone forever.
A user who walks past a song they cannot pick up has been robbed by a
spreadsheet. There is no version of this that does not make the free tier feel
punitive, and a punitive free tier does not convert — it uninstalls.

**A garden size cap.** Same objection, delayed. It also gets worse the longer
someone uses the app, which is precisely backwards.

**Selling a bigger reveal or discovery radius.** See `PROXIMITY-REVEAL.md`.
Selling a way to walk less is selling a way to use Meadow less, and it would
give two people standing in the same place different maps.

**Gating any map look, garden sort, filter or search.** These are not features,
they are the absence of frustration. Charging for them reads as sabotage.

**Ads.** A location app that knows where you are and shows you advertising is a
different, worse company.

---

## What this tier is not

Being straight about it: **this is a modest tier today.** A handful of working
benefits, and none of them is the reason somebody downloads
Meadow. It is priced correctly at $4.99 and it would not be worth $7.99.

What would make it obviously worth paying for — all of it already half-built,
none of it invented here:

- **Full-track playback.** Currently impossible — Meadow plays 30-second
  previews only, and switching to Apple Music does *not* change that. If this
  ever becomes possible it is a far stronger tier than anything above, and the
  pricing should be revisited entirely.
- **Notifications that fire on a real backend.** "Your seed was picked up"
  currently only fires from the mock simulation. A planter who gets told,
  hours later, that a stranger stopped for their song is the single most
  emotionally effective thing this product could do — and it is a paid-tier
  feature in the making, because only paid users plant enough for it to matter.

Neither should be promised in copy until it is true.

---

## Unit economics, roughly

At **$4.99/month** with Apple's 30% first-year cut, each subscriber nets
**$3.49/month**. Running costs today are a Mac mini already paid for, a domain,
and the $99/year Apple Developer Program.

**Three subscribers cover the developer membership.** Everything past that is
either profit or a reason to move off the mini. That is a comfortable position
to be in and it means the pricing does not have to be aggressive — which is
exactly why it should not be.

---

## App Review checklist for the paywalls (0.3.2)

Every surface that sells (the full paywall and the three mini paywalls) shows,
from StoreKit's live `displayPrice`, never typed prices:

- The price billed as the largest price text: the plan card's price with its
  period ("$35.99 a year"), and above the button "1 week free, then $35.99 a
  year". "Works out to $3.00/mo" and "Save 40%" are smaller, secondary lines.
- The terms (Schedule 2): "Meadow+ Yearly. Free for 1 week, then $35.99 a
  year, charged when the trial ends. Renews automatically every year until you
  cancel. Cancel at least 24 hours before it renews in Settings › Apple
  Account › Subscriptions." Pinned by `PlusMembershipTests`.
- Restore Purchases, Terms of Use (EULA) and Privacy Policy. Terms of Use
  points to Apple's standard EULA, because plantasong.com/terms still says
  Meadow+ is not on sale. Switch it to /terms once that page describes the
  subscription, and put the same EULA link in the App Store description.
- The close button from the first frame; a spinner while plans load, then the
  reason and Try again (the fetch gives up after 15 seconds).

Settings › Meadow+ hands cancelling, plan changes and refunds to Apple
(`manageSubscriptionsSheet`). Neither product is Family Sharing enabled in
`Meadow.storekit`; enable it in both places together or not at all.
