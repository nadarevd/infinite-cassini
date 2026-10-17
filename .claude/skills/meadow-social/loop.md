# Weekly report and evolution loop (phase 3, not built yet)

Nothing here runs today. This is the design so drafts are tagged correctly from day one.

## Data (home server, never the laptop)
A `social-metrics` container next to Postiz pulls metrics nightly through official APIs (Postiz API, X owned reads, LinkedIn share statistics, TikTok and Instagram insights) into SQLite. It joins them with the genes in each `posted` queue file.

Tables: `posts`, `genes`, `metrics`, `funnel` (from plantasong.com/beta UTM click counts), `bandit`.

## Metrics
- Quality: engagements / impressions, at a fixed age (X 48 h, LinkedIn 7 d, TikTok/Reels 7 d, Instagram 7 d), normalised by followers at posting time.
- Value: tracked clicks on plantasong.com/beta per post (UTM campaign = file slug), and later signups by referral code.
- North star is not a social metric: time-to-first-collect and seeds per km² downtown.

## Weekly report (`growth/reports/<YYYY-Www>.md`)
1. Top 3 and bottom 3 posts per channel with their genes.
2. Gene scores (Beta posterior mean and 90% interval) per channel.
3. Funnel: page views, TestFlight clicks, by source.
4. Suggested gene mix for next week, with at least 25% exploration and the 20% brand share untouched.
5. Anything rejected and why, so the skill stops proposing it.

## Method
Beta-Binomial Thompson sampling per gene value, one bandit per channel, after about 40 posts per channel. No regressions until about 200 posts. Exclude launch week. The owner reviews the suggestions by hand every week; the loop proposes, it never posts.
