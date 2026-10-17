# Approval workflow

## Folders
- `growth/queue/`: one file per post, `<YYYY-MM-DD>-<channel>-<slug>.md`.
- `growth/media/`: raw footage and exports the owner adds, named after the queue slug. Large files stay out of git (see growth/README.md).
- `growth/reports/`: weekly reports (phase 3).

## Frontmatter

```yaml
channel: x | linkedin | tiktok+reels | instagram | producthunt | reddit
scheduled_for: 2026-10-20T08:30-04:00
status: draft | approved | scheduled | posted | rejected
genes: {...}            # genes.md
media_needed: [...]     # shot list summary; details in the body
utm_link: https://www.plantasong.com/beta?utm_source=x&utm_medium=social&utm_campaign=<slug>
fallback_link: https://testflight.apple.com/join/YaWctb12
facts_used: [F1, F7]    # ids from docs/marketing/facts.md
manual_only: false      # true for Reddit
posted_url:             # owner fills after posting
rejected_reason:        # owner fills if rejected
```

## Statuses
1. `draft`: written by the skill. Only state the skill may set.
2. `approved`: the owner read it, edited it into his own words, and the media exists.
3. `scheduled`: in Postiz (phase 1) or a reminder for manual posting.
4. `posted`: live. Owner adds `posted_url`.
5. `rejected`: owner adds `rejected_reason`. The skill reads these to avoid repeats.

## Publishing
- **Now (phase 0):** the owner posts by hand from his own phone or computer. Not from the corporate laptop's agents.
- **Phase 1:** self-hosted Postiz on the home server. Only `approved` files are sent, and they land in Postiz as drafts. The owner presses schedule in the Postiz UI. That is the second human approval. Keys live on the server, never on the laptop.
- Reddit never goes through Postiz.
