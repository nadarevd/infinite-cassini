# Meadow — Free and Meadow+

The consumer subscription. Creator and Business are deliberately out of scope
here.

Every feature named below already exists in `docs/FEATURES.md`. Nothing here is
invented, and where something is currently broken this document says so rather
than selling it.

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
- The full 150 m discovery, 80 m reveal and 50 m collect radii — identical to paid.
- All four map looks: Meadow, Standard, Hybrid, Satellite.
- Clustering, the genre filter, the live distance counter, growth stages.

**Your garden — permanent and complete**
- Everything you have ever collected, forever.
- Search across title, artist and album.
- All five sorts and all filters — newest, oldest, A–Z by song, A–Z by artist,
  most picked up, plus growth stage and genre.
- The garden map.

**Planting — a real taste, not a tease**
- **10 seeds a week**, resetting Monday.
- Each lives **7 days**.
- A 140-character note on each one.
- Your seeds grow through Sprout → Bloom → Tree as people find them.

**The social half — entirely free**
- Post, reply, repost, like. 500 characters, four attachments.
- Your neighbourhood and city feeds.
- Follow anyone, be followed, full profiles.
- Keyword search across posts, songs and people.
- Your profile: photo, banner, bio, and one song pinned to it.

**Everything else**
- All five weekly quests.
- Day and Week walking history.
- Notifications.

That is a genuinely good free app. It should be — the map is worthless without
people on it, and every free user is content for every other user.

---

## Meadow+ — five things, one idea

Deliberately five. A long list reads as padding and converts worse than a short
one that means something.

### 1. Plant as often as you want
No weekly allowance, no counting, no Monday. *(Free: 10 per week.)*

### 2. Your seeds live 30 days instead of 7
The headline feature, and the one that needs explaining because its real value
is second-order: **a 7-day seed rarely survives long enough to be found by ten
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

### 5. Your markers, your colours
Gold, Neon and Vinyl marker skins, plus the **+** beside your name.
⚠️ **Prerequisite — see "Fix before charging" below. Do not ship this bullet
until it is true.**

---

## Price

| | Price | Notes |
|---|---|---|
| **First month** | **$0.99** | Introductory offer, once per Apple ID |
| **Monthly** | **$3.99** | Already configured as `com.dnadarevic.Meadow.plus.monthly` |
| **Yearly** | **$24.99** | Already configured. $2.08/mo — **48% off** monthly |

Both product ids and both prices already exist in `Meadow.storekit`. The only
change required is the introductory offer.

### Replace the free trial with the $0.99 month

Today the monthly product carries a **3-day free trial** and yearly carries a
**1-week free trial**. Both are wrong for this product, for a reason specific to
it:

> **Meadow's value only appears when you walk somewhere you don't usually go.**
> Three days can easily contain zero such walks. A user can take the trial,
> commute to work and back six times, see nothing new, and cancel — having
> never experienced the product at all.

A **paid month** is the shortest honest evaluation window. It covers four
weekends, which is where the walking actually happens. It also self-selects: a
person who pays 99 cents has decided something, where a person who taps "free
trial" has decided nothing.

**Two mechanical consequences, both important:**

1. **An introductory offer is once per Apple ID per subscription group.** The
   group can therefore carry exactly one. Put the $0.99/1-month offer on
   **monthly** and remove the intro from **yearly** — otherwise whichever the
   user takes first burns the other.

2. **The paywall currently pre-selects yearly.** With the offer on monthly, that
   is now backwards: it hides the thing that makes the first tap cheap. Change
   the default selection to **monthly**, and surface yearly later —
   in the subscription settings screen, and once around day 25.

---

## The paywall

Six contextual reasons already exist, each naming what the user was just trying
to do. Keep that; it is the single best thing about the current paywall.

**Perk list — replace the current five with these, in this order:**

```
Plant as often as you want — no weekly limit
Your seeds live 30 days instead of 7, long enough to grow
Export your garden to an Apple Music playlist
Your whole walking history — month, 6 months, a year
Gold, Neon and Vinyl markers, and the + beside your name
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

Three of these are correctness problems, not polish. **Do not take money while
any of the first three are true.**

| # | Problem | Why it blocks | Effort |
|---|---|---|---|
| 1 | **Marker skins render nowhere.** They are selectable, premium-gated, persisted and sold on the paywall — but no marker view reads them. "How your planted seeds look on everyone's map" is false. | You would be charging for a feature that does not exist. Either make `SeedMarkerView` read the planter's skin, or delete the bullet and the swatches. | S |
| 2 | **The Garden's "Export playlist" button has no premium check**, while the Import sheet's does. | A free user can take a paid feature from another screen. Anyone who notices concludes the paywall is theatre. | XS |
| 3 | **Terms of Use and Privacy Policy do not exist.** The paywall links `sheepjet.net/meadow/terms` and `/privacy`; neither page is live. | **App Store Guideline 3.1.2 rejection.** Not optional. | S |
| 4 | `is_premium` has no column on the server, so the **+ badge can never appear** on a real profile. | You would be selling a badge nobody else can see. | S |
| 5 | Playlist export needs a **paid Apple Developer membership** and MusicKit enabled. | It is one of the five perks and it is currently dormant. You need the membership to ship at all, so this resolves itself — but confirm it before the copy promises it. | — |
| 6 | Quest rewards promise marker skins and bonus drops that **nothing grants**. | Free-tier dishonesty poisons paid-tier trust. Either implement them or rewrite the reward strings as flavour. | M |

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

Being straight about it: **this is a modest tier today.** Four working
benefits, one broken one, and none of them is the reason somebody downloads
Meadow. It is priced correctly at $3.99 and it would not be worth $7.99.

What would make it obviously worth paying for — all of it already half-built,
none of it invented here:

- **Marker skins actually rendering** (#1 above). This is the cheapest
  meaningful win on the list: it turns a dead bullet into a real identity
  feature that every other user can see.
- **Full-track playback.** Currently impossible — Meadow plays 30-second
  previews only, and switching to Apple Music does *not* change that. If this
  ever becomes possible it is a far stronger tier than anything above, and the
  pricing should be revisited entirely.
- **Notifications that fire on a real backend.** "Your seed was picked up"
  currently only fires from the mock simulation. A planter who gets told,
  hours later, that a stranger stopped for their song is the single most
  emotionally effective thing this product could do — and it is a paid-tier
  feature in the making, because only paid users plant enough for it to matter.

None of those three should be promised in copy until they are true. The first is
a day's work; the second is a licensing question; the third arrives with the
server.

---

## Unit economics, roughly

At **$3.99/month** with Apple's 30% first-year cut, each subscriber nets
**$2.79/month**. Running costs today are a Mac mini already paid for, a domain,
and the $99/year Apple Developer Program.

**Three subscribers cover the developer membership.** Everything past that is
either profit or a reason to move off the mini. That is a comfortable position
to be in and it means the pricing does not have to be aggressive — which is
exactly why it should not be.
