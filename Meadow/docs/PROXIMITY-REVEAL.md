# Proposal: hide what a seed is until you're close

**Status:** built. `GameRules` in `Meadow/Meadow/Models/Seed.swift` sets
`discoveryRadius` 500 m and `collectRadius` 50 m, and since 0.3.0
`revealRadius = collectRadius`, so reveal and collect are one 50 m ring. Beyond
50 m a seed is a mystery marker (`SeedReach`, `SeedMarkerView`), and the server
sends no track and no message (`nearby_seeds` in `005_seed_distance.sql`).
The proposal below is kept for its reasoning. Distances in it were first
200 m / 60 m / 25 m, then shipped as 150 m / 80 m / 50 m in 0.2.0; the current
values are 500 m / 50 m / 50 m (checked 16 October 2026).

**Question asked:** should the discovery radius be split into two — one
that tells you *something is there*, and a closer one that tells you *what it
is*?

**Answer: yes, and it is one of the highest-value changes available to the
product. Three bands, not two. Do not ever sell it.**

---

## The problem it fixes

Before this change, the map revealed everything within the discovery radius: album art, title, artist, genre,
how many people picked it up, and how long it has left. The genre filter goes
further and lets you narrow the map to only the kind of music you already like.

Read that as a behaviour and it is alarming. **The app currently helps you
decide which songs are not worth walking to.** A user standing still can survey
the discovery circle, evaluate six seeds on artwork and artist alone, reject five of
them, and walk to one — or, quite often, to none.

That is exactly backwards. Meadow's only real asset is that it makes people
walk. Every feature that lets you evaluate a seed before walking to it converts
a walk into a decision not to walk.

Pokémon Go got this right by accident and then on purpose: the nearby tracker
tells you something is there, and refuses to tell you what until you go. The
uncertainty is the engine.

---

## The recommendation: three bands

| Band | Distance | What you see |
|---|---|---|
| **Sensed** | 150 m → 80 m | An anonymous marker. Growth stage only — sprout, bloom or tree. No art, no title, no artist, no genre. |
| **Revealed** | 80 m → 50 m | The album art resolves and the title appears. By now you have already committed to the walk. |
| **Collectable** | ≤ 50 m | Unchanged. |

Two bands would work. Three is better, because the middle band is where the
payoff lands — the moment the cover fades in at eighty metres is the reward for
the decision you made at a hundred and fifty, and putting that moment at the same
instant as collection wastes it.

### Why growth stage survives the anonymity

A seed that ten people have picked up is a *tree*; one nobody has touched is a
*sprout*. Keeping that visible at distance does three things:

1. **It makes the walk a bet rather than a coin flip.** "Someone planted
   something here and eleven people thought it was worth stopping for" is a
   real reason to move. "Something is here" is not.
2. **It creates pull toward popular seeds**, which concentrates people in the
   same places, which is how a neighbourhood starts to feel inhabited rather
   than merely populated.
3. **It gives planters a reason to plant well.** Under today's rules a seed's
   only advertisement is its cover art, so the incentive is to plant songs with
   good artwork. Under this rule the incentive is to plant songs people
   actually stop for.

---

## What it costs

### The map gets less beautiful — and then more

The honest objection: right now the map's whole visual identity is album covers
scattered across streets, and this proposal deletes most of them.

But it replaces a static picture with a transition. A field of anonymous
markers that **bloom into album art as you approach** is a better thing to look
at than a field of covers that never changes, and it gives the app a signature
animation it currently lacks. The seed markers already animate by growth stage;
this gives that animation a job.

Design the sensed marker properly — a soft pulsing disc in the growth-stage
colour, sized by stage, with the existing planted stem — and the map reads as
alive rather than as a list of pins.

### It breaks the genre filter

If a seed's genre is hidden until 80 m, the Explore map's genre filter cannot
work at distance. There are three options and only one is right:

- ~~Leak genre at distance.~~ Undermines the whole change; genre is most of what
  people use to pre-reject.
- ~~Keep the filter but apply it only in the revealed band.~~ Confusing: seeds
  would appear and vanish as you walk.
- ✅ **Move the genre filter to the Garden and delete it from the map.**
  Filtering makes sense over things you already own. It does not make sense over
  things you have not yet earned.

That is a real feature removal and should be treated as one.

### Some users will resent it

"I walked 150 m for a song I hate" is a genuine complaint and it will be left in
reviews. Mitigations, in order of how much they help:

1. **The growth stage signal** above — most of the fix.
2. **Keep the planter's note visible at distance.** A note is written by a
   person about why they left it there; it is atmosphere, not metadata, and it
   sells the walk without spoiling it.
3. **Never make a wasted walk feel wasted.** The distance still counts toward
   your stats and the Wanderer quest whether or not you liked the song.

---

## What it does to the rest of the app

| Area | Effect |
|---|---|
| Auto-collect | Unchanged. It fires at 50 m, inside the revealed band. |
| Clustering | **Improves.** Anonymous markers cluster far more cleanly than album art, because there is no "which cover is on top" problem. |
| The seed sheet | Should refuse to open in the sensed band, or open in a redacted state. Opening a full sheet from 150 m would restore exactly what this removes. |
| The community feed | Already correct — it names the room and never the point. This change makes the feed and the map consistent rather than in tension. |
| Screenshots / App Store | Slightly harder. The current map screenshots sell the product well. Shoot the reveal as a sequence instead. |

---

## Do not sell this

There is an obvious and very bad monetisation idea here: **sell a bigger reveal
radius.** Meadow+ users see what a seed is from 500 m; free users have to walk.

Do not do it, for three reasons:

1. **It is pay-to-skip-the-product.** The walking is the product. Selling a way
   to walk less is selling a way to use Meadow less.
2. **It makes the free tier worse rather than the paid tier better** — the one
   pattern that reliably produces cancellations and one-star reviews.
3. **It breaks the shared world.** Two users standing in the same place would
   see different maps, and the paid one would be strictly better at the core
   loop. Location games that do this get a reputation they do not recover from.

The reveal bands must be **identical for everyone, free and paid**. This is a
game rule, not a lever.

---

## Recommended tuning

Ship it with these numbers and expect to change them:

*(Shipped values today: sense at 500 m, reveal and collect together at 50 m,
refetch every 150 m. Crossing the reveal ring reveals one seed at a time via
`reveal_seed`. The original recommendation follows.)*

- **Sense at 150 m** — the discovery radius, so the discovery ring on the map
  still means what it means.
- **Reveal at 80 m** — `GameRules.revealRadius`. Crossing it triggers its own
  refetch, separate from `GameRules.refetchDistance` (60 m). About 50 seconds
  of walking from the edge of the ring.
- **Collect at 50 m** — `GameRules.collectRadius`.

All three belong in `GameRules` beside the existing constants, and the reveal
distance should be the first thing you tune once real users are walking.

---

## Effort

Medium. The pieces:

- One new constant and a per-seed `isRevealed` derivation from live distance.
- A redacted variant of `SeedMarkerView` plus the bloom transition.
- The seed sheet's redacted state.
- Removing the map's genre filter and moving it to the Garden.
- The backend should eventually **stop sending track metadata for unrevealed
  seeds at all** — otherwise the hiding is cosmetic and anyone reading the
  network traffic can defeat it. Client-side first is acceptable for a beta;
  server-side redaction is required before launch.

That last point matters more than it looks: a hiding mechanic that only exists
in the UI is not a mechanic, it is a suggestion.
