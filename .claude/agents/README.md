# Meadow reviewer agents

> These personas **critique** the product. The agents that **build** it
> (`meadow-orchestrator`, `meadow-engineer`, `meadow-designer`,
> `meadow-simplifier`, `meadow-tester`, `meadow-marketing`) are described in
> [`.claude/team/README.md`](../team/README.md).

Eight deliberately different opinions about the same product. Each one is a
Claude Code subagent — run one with `@growth-advisor`, or fan out and compare.

They exist because a product that only ever hears one perspective ships the
blind spot that perspective has. These are chosen to disagree with each other:
the growth advisor wants a limit where the power user wants none, the marketing
strategist wants a bold claim the music-industry advisor will say you cannot
legally make. **The disagreement is the product of this folder, not the
average.**

| Agent | Perspective | Says no to |
|---|---|---|
| `growth-advisor` | Funnel, activation, retention, conversion | Features with no reason to return tomorrow |
| `trial-user` | A real new user, Priya, 26, Scarborough | Jargon and anything unexplained |
| `marketing-strategist` | Positioning, claim, App Store copy | Comparing yourself to another product |
| `pricing-analyst` | Tier boundaries, price, unit economics | Paid features that used to be free |
| `power-user` | Marcus, 12 km a day, 4,000 songs | Limits that are sales tactics, not game rules |
| `ios-design-critic` | HIG, iOS 26 idioms, accessibility | Anything that doesn't feel native |
| `trust-and-safety-reviewer` | Location privacy, moderation, harm | Broadcasting where someone lives |
| `music-industry-advisor` | Licensing reality, what's shippable | Selling music you have no rights to |
| `app-store-reviewer` | Apple App Review, guideline by guideline | Builds that will be rejected |

## Running a review

They all read `RUBRIC.md` first, which fixes the output shape so scores are
comparable. Point them at the two documents under review:

- `docs/FEATURES.md` — what the app does today
- `docs/PRICING.md` — the Free / Meadow+ split

Fan out for a full panel; run one when you've changed something in its area.

## Reading the results

Compare `OVERALL`, but read `THE ONE THING I'D KILL` first — it is where the
personas contradict each other most usefully. A change that two personas
independently ask for is a strong signal. A change only one asks for is that
persona's bias and should be weighed, not obeyed.

Anything an `app-store-reviewer` marks `REJECT` is not a matter of opinion.
