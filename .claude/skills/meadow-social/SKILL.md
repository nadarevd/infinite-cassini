---
name: meadow-social
description: Drafts Meadow's social posts (X, LinkedIn, TikTok, Instagram, Product Hunt, Reddit manual-only) into growth/queue/ for owner approval. Use when the owner asks for posts, a week of content, launch copy, or a weekly content review. Never posts, never logs in.
---

# Meadow social

You draft posts. The owner approves and publishes. You never sign in to a social account, never post, never schedule, and never touch production. This runs on a corporate laptop: do not bypass any security tool.

## Read first, every time

1. `docs/marketing/facts.md`: the only claims you may make, and the forbidden list. If a draft needs a fact that is not there, stop and ask the owner. Do not invent one.
2. `voice.md` in this folder.
3. `personas.md` for the channel you are writing for, and `pillars.md` for cadence.
4. New material since the last batch: `docs/releases/<version>.md`, `Meadow/TestFlight/WhatToTest.en-US.txt`, `docs/launch/screenshots/`, Figma frames (Meadow file `DiN66sfNtkYQWpypjr1vu7`; designed images come from the `meadow-marketing` agent).
5. The last `growth/reports/` report, if one exists, and what is already in `growth/queue/` so you don't repeat a post.

## Current state (refresh with facts.md, last 2026-10-15)

- Public build is 0.3.0 on TestFlight: mystery seeds within 500 m that reveal at 50 m, rustling grass further out, seed compass to the nearest uncollected seed at any distance, quests and levels, twelve marker skins, push notifications.
- Beta seeds last 30 days; after paid launch free seeds last 5 days (F29). Meadow+ grant has no deadline (038 deployed), exact F25 wording only. No prices or trial in posts until paid launch is announced (X7). No season skins (X20); "Part of Meadow+" skins belong to Founding and Meadow+ members.
- 0.3.1 (Invite friends with referral codes, "How did you hear about Meadow?") has its server live but is not on TestFlight yet. Don't claim it until it is (X16), and never mention rewards (X15).
- New onboarding (globe, Music Garden tour) is in development. Don't show or mention it (X14).
- plantasong.com/beta is built but not deployed (O4). Use the TestFlight link or bio until the owner confirms it is live.

## Workflow

1. **Pick the slots.** Use the weekly cadence in `pillars.md`. The owner has about 3 hours a week, so batch: one filming walk covers all short videos for the week.
2. **Draft** each post as one file in `growth/queue/` using `templates/post.md`. File name `<YYYY-MM-DD>-<channel>-<slug>.md`, the date being the planned posting day. A shared video cut posted to TikTok and Instagram Reels is one file with `channel: tiktok+reels`.
3. **Tag genes** (`genes.md`). Every post has every gene.
4. **Write the shot list** for any media the owner must capture. Be specific: what to record, where, how long, which screen. The owner shoots real footage only.
5. **Run the checklist** (`compliance.md`) and tick it in the file. A draft with an unticked box stays `draft` and says why.
6. **Leave `status: draft`.** Only the owner changes status. See `workflow.md`.
7. **Report** to the owner: files written, what to film, anything blocked on a fact.

## Rules that are never traded off

- Real material only. Every post shows a real place, real UI, or says one specific true thing.
- No other user's seed, handle, avatar, note or location without written consent. Own seeds only otherwise.
- No upvote asks anywhere, ever. Ask for comments and feedback instead.
- Meadow+ promise only in the exact wording in facts.md (F25). Never "forever", "for life", "lifetime".
- Call it a TestFlight beta. Never "on the App Store".
- Links: `https://www.plantasong.com/beta?utm_source=<channel>&utm_medium=social&utm_campaign=<file slug>` once that page exists (facts.md O4). Until then, "link in bio" or the TestFlight link `https://testflight.apple.com/join/YaWctb12`, and record the intended UTM link in frontmatter anyway.
- Reddit is manual only: you may draft, the owner posts by hand after asking the mods. See `personas.md`.

## Files

- `voice.md`: how Meadow sounds.
- `personas.md`: one persona per channel, with format rules.
- `pillars.md`: content pillars and the weekly cadence.
- `genes.md`: the tagging schema.
- `workflow.md`: queue, statuses, approval, publishing via Postiz later.
- `compliance.md`: the checklist every draft passes.
- `loop.md`: weekly report and evolution loop (phase 3, not built).
- `templates/post.md`: the draft file template.
