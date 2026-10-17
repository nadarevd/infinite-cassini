# growth

Meadow's social posts, from draft to posted. The rules, voice and channel personas live in the `meadow-social` skill (`.claude/skills/meadow-social/`). The claims every post may make are in `docs/marketing/facts.md`.

## Folders

- `queue/`: one Markdown file per post, named `<YYYY-MM-DD>-<channel>-<slug>.md` (the date is the planned posting day). Frontmatter holds the channel, time, status, genes, media needed and the UTM link. The body holds the copy, the shot list, owner notes and the compliance checklist.
- `media/`: footage and exports for a post, in a folder named after its slug. Keep big video files out of git (add them to `.gitignore` or keep them on the home server) and commit only small stills if useful.
- `reports/`: weekly reports, `<YYYY-Www>.md`. Empty until the metrics loop exists (phase 3 in the skill's `loop.md`).

## Workflow

1. Ask Claude for a batch ("draft next week's posts"). The skill writes files with `status: draft`.
2. Once a week (about 30 minutes) read the queue. Rewrite each post into your own words, fill any `[REPLACE ...]` or `[OWNER ...]` markers, tick the owner boxes in the checklist.
3. Capture the media on one walk, using the shot lists. Real footage and real screen recordings only.
4. Set `status: approved`, or `rejected` with `rejected_reason` (the skill reads these and won't repeat them).
5. Post. For now by hand. Later, approved files go to self-hosted Postiz on the home server as Postiz drafts, and you press schedule there. Set `status: posted` and `posted_url`.

Reddit drafts are always posted by hand, after asking the subreddit's mods.

## Status values

`draft` (only state Claude sets), `approved`, `scheduled`, `posted`, `rejected`.

## Links

Every post carries a `utm_link` to `https://www.plantasong.com/beta?utm_source=<channel>&utm_medium=social&utm_campaign=<file slug>`. That page is built on build/0.3.1 but not deployed yet (facts.md O4). Until it is live, use `fallback_link` (the TestFlight link) or "link in bio".
