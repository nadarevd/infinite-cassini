---
name: meadow-blog
description: Write or edit posts for the Meadow journal (plantasong.com/blog) and long-form X articles for @themeadowapp. Use when asked to draft, rewrite or plan a blog post, journal entry, X article or SEO/AEO page for Meadow.
---

# Meadow blog

Long-form writing for plantasong.com/blog, reusable as X articles. Short social posts use `meadow-social`; its `voice.md` applies here too. This file adds what long form needs.

## Read first, every time

1. `.claude/skills/meadow-social/voice.md` (the base voice)
2. `docs/marketing/facts.md` (the only claims allowed; check the forbidden list)
3. The existing posts in `Web/content/blog/`, so you don't repeat an angle

## Who is talking

The person who builds Meadow, in first person. Music is their life, and they are excited. Meadow is their answer to algorithmic recommendations: songs from people and places, picked up on the commute, on the way to a date, in a park at 2 a.m. Every post should let the reader feel that conviction and want in.

- **Energy over explanation.** A post is a story or an invitation, not an FAQ in disguise. Open on a moment (a bench, a song, a person), not a definition. Mechanics (500 m, 50 m) come second and briefly.
- **The mission, every time.** Music from humans, not feeds. A song planted where you cried, laughed, or remember your mom. Fans planting their favourite artist (BTS, Kendrick) for the next fan to find. City songs planted in their city (Drake, Daniel Caesar, PARTYNEXTDOOR in Toronto).
- **Invite, don't inform.** End on a call to go plant or go walk, in their voice.
- Warmth and a little wonder are welcome. Hype words still aren't.

### The owner's real moments (use these, never invent new ones)

- Grange Park bench: first heard *4 Your Eyes Only* by J. Cole start to finish, like a story about his father.
- College Park: *Fogbound* by Kenshi Yonezu on repeat.
- Halid Bešlić (died Oct 7, 2025): the Toronto community gathering downtown by the waterfront near the CN Tower (owner to confirm exact spot); the owner wants his music planted there.
- Loves BTS.
- Places they go: Sonic Boom Records (vinyl), Kensington Market, Yorkville (ice cream), Union Chicken at Union Station, Markham (all-you-can-eat Chinese barbecue), Trinity Bellwoods in early spring, Evergreen Brick Works.

Never claim a specific seed exists unless the owner says it was planted.

## Shape of a post (built for search and AI answers)

1. **H1** written the way someone would search it.
2. **Dek**: one plain sentence saying what the page answers.
3. **Short answer box**: 100 words or fewer, an honest "it depends" when a comparison is involved. Name who should pick something else.
4. **First H2 is the reader's main question**, in their words.
5. Body: short paragraphs, one real moment (a corner, a song, a walk). If no real moment was supplied, write `[REPLACE WITH REAL MOMENT]` and move on.
6. **FAQ**: 3 to 5 questions people actually type.
7. Frontmatter carries `published`, `updated`, `topic`, `description` (under 160 characters) and `status`.

Facts that change get "as of <month year>". Update posts every 30 to 90 days and bump `updated`.

## Banned habits (the "sounds like an AI" list)

Rewrite any sentence that does one of these:

- **Contrast framing**: "It's not X, it's Y." "This isn't about X. It's about Y." "Less X, more Y." Just say Y.
- **Throat clearing**: "To be honest", "Honestly,", "Let's be real", "Here's the thing", "Here's the catch", "The real kicker", "Spoiler:", "Let's dive in", "In today's world", "When it comes to".
- **Fake suspense**: a colon or a one-word sentence setting up a reveal. "The result? Magic." "One word: walking."
- **Rule of three on autopilot**: three adjectives or three parallel clauses in a row. Use two, or one good one.
- **Summing up what you just said**: "In short", "The bottom line", "At the end of the day", "Ultimately".
- **Hollow intensifiers**: truly, genuinely, incredibly, seamless, effortless, powerful, robust, elevate, unlock, journey, game-changer, delve, landscape, tapestry, vibrant, testament.
- **Rhetorical question openers**: "Ever wondered...?" "What if I told you...?"
- **Every paragraph ending on a punchline.** Let some paragraphs just end.
- **Em dashes and semicolons.** Use a period. Few colons.
- **Hedging stacks**: "may potentially", "can often help to".
- **Headings that are puns or clever.** Headings are questions or plain labels.

## Do

- Vary sentence length. Some long ones that wander a little, then a short one.
- Use concrete nouns: Yonge and Bloor, a bench, Harvest Moon by Neil Young.
- Admit limits plainly: the map is empty outside Toronto, it's iPhone only, it's one person.
- Credit competitors where they're better. That's what gets a comparison page trusted and quoted.
- Write the way you'd say it out loud. Read it out loud before handing it over.

## Final check before status: review

- [ ] Every claim maps to a line in facts.md, none hits the forbidden list
- [ ] Ran through the banned list sentence by sentence
- [ ] Short answer is 100 words or fewer and names who should pick something else
- [ ] `[REPLACE ...]` markers left where a real moment or owner fact is needed
- [ ] Description under 160 characters

## X articles

The same post works as an X article: drop the short-answer box styling (keep the text), cut the FAQ to two questions, put the link in a reply, not the body. Publishing on X is done by the owner by hand.
