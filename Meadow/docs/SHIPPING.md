# Shipping Meadow 1.0 with Meadow+

Target: App Store submission within a month. Last verified 9 September 2026.

Everything below was checked against the running app and the live server, not
recalled. Where something is a rejection risk it cites the guideline.

---

## Where this stands

The four hard blockers this document opened with are **done**, and so is most
of Meadow+. What is left is one real gap in the app, one thing App Review will
see, and a short list of tasks that need a card or a browser.

| Was blocking | Now |
|---|---|
| Legal pages 302'd to a Cloudflare Access login | Live at `plantasong.com/terms` and `/privacy` |
| No report, block or mute anywhere | Built, filtered server-side, verified against live data |
| No password reset | Built; a real reset arrived in an inbox |
| Email verification dormant | On, over Workspace SMTP with a tested Resend fallback |
| Entitlement never left the device | Mirrored to `is_premium` on every change |
| Marker skins sold and rendered by nothing | Joined into the map query and drawn as an outer ring |
| Backups on the same disk as the database | Encrypted nightly, one OAuth step from offsite |

---

## Still blocking submission

### 1. A reviewer will see an empty map — Guideline 2.1

App Review runs in Cupertino. Meadow shows seeds within 500 m. There will be
none, so a reviewer sees a blank map and concludes the app does not work.

1. **The interactive tour already exists** and demonstrates the loop without
   local seeds. Make it reachable after onboarding — Settings → "How Meadow
   works" — and say so in App Review Notes.
2. **Seed real content around Apple Park** before submitting. Twenty plantings
   from a couple of accounts. It is your own content in a real place.
3. **App Review Notes** naming the location requirement, the tour, and a test
   account.

**An afternoon. Blocking in practice** — a 2.1 rejection costs a review cycle.

### 2. Configure the subscriptions in App Store Connect

Owner decision, 15 October 2026 (the earlier $0.99 first month was not
adopted; see `PRICING.md`). App Store Connect is the authority, and needs:

- `com.dnadarevic.meadow.plus.monthly` at **$4.99**, **no** introductory offer
- `com.dnadarevic.meadow.plus.yearly` at **$35.99** with a **1-week free trial**
  (one introductory offer per subscription group per Apple Account)
- `Meadow.storekit` kept in step for local testing; the paywall preselects yearly

**Sandbox grants.** Sandbox and TestFlight purchases will not grant Meadow+
until public release (server flag on sheepjet `fix/meadow-plus-guards`). App
Review buys in sandbox, so before submitting the paid build the owner must
allow sandbox grants or allowlist the review account.

### 3. Profile photos never leave the device

`AppModel.media` is still `LocalProfileMediaStore()`, so an avatar's URL is a
`file://` path that means nothing to any other device. Every profile but your
own is a placeholder, and post photos have the same problem.

`RemoteProfileMediaStore` exists and the auth service has a `/media` endpoint —
the missing half is pointing one at the other, plus somewhere durable for the
bytes.

**1 day.** Not a guideline violation, but for a social app it is close to fatal,
and it is the largest remaining gap in the app itself.

### 4. Nothing hidden in the binary — Guideline 2.5.19

Apple removes apps, and can end the developer account, for hidden, dormant or
undocumented features, even unreachable ones. Reviewers run `strings` on the
binary: a test switch that is only "turned off" still reads as hidden.

**Rule.** Dev-only code is `#if DEBUG` around the definition *and* every call
site, so a Release build does not contain it at all. A runtime flag that is
false in Release is not enough.

**Before every upload** (TestFlight or App Store), audit the archive:

```sh
Meadow/scripts/audit-release-binary.sh --archive ~/Library/Developer/Xcode/Archives/<date>/Meadow*.xcarchive
# the build for App Review:
Meadow/scripts/audit-release-binary.sh --store --archive <archive>
```

With no arguments it builds Release for the iOS Simulator and audits that. It
runs `strings` and `nm` over the app and the Live Activity extension and fails
on anything in `scripts/release-audit/forbidden.txt` (mock, autopilot, debug,
simulate, fixture, unlock, screenshot, backend switch, localhost, staging, test
accounts, `MEADOW_*` launch variables...). Only a string that is not a feature
goes in `allowlist.txt`, with a reason.

What Debug builds have and Release builds do not contain: the demo world
(`MockBackend`, `MockFixtures`, demo music library and queue, invented walking
history, the community simulation), every autopilot scene and its `MEADOW_*`
environment variables, `MarkerGallery`, `QuestFixtures`, the walk simulator and
walk speed sheet, the multi-area rustle experiment, onboarding v3 (all of
`Views/Onboarding/V3`), Settings › Backend and Settings › Developer (paywall
previews, "Meadow+ as", premium override, re-scatter, reset), and the
`meadow.dev.*` defaults.

**Selling.** With `BetaMode.paidLaunch == false` the paywall and purchase path
are in the binary but unreachable, which is fine on TestFlight and dormant on
the App Store. So the build submitted to App Review is the paid-launch build:
`paidLaunch = true`, both subscriptions attached to the submission, "Manually
release this version", released on launch day. `--store` fails until then.
Selling is never switched on by the server. Before submitting it:

1. Set `meadow_paid_launch_date()` to the launch date (a migration).
2. Make the review demo account a *free* member (`plus_status = 'free'`), or
   it is Founding and never meets the paywall the reviewer must test.
3. Put that account's user id in `MEADOW_APPSTORE_SANDBOX_ACCOUNTS`, since App
   Review buys in the sandbox.
4. Paste the server-switch disclosure into the review notes.

---

## Needs a card or a browser

None of these are code. Each is about half an hour.

| Item | Why it is stuck | What it unblocks |
|---|---|---|
| `rclone config` for Google Drive | One OAuth step in a browser | Backups actually leaving the machine. They are encrypted and waiting locally. |
| Store the age private key | It exists in a session transcript and nowhere else | Without it the offsite backups are landfill. Free to regenerate until the first push, expensive after. |
| Resend API key | Signup | Removes the single point of failure on the front door: verification gates signup, so no mail means no new accounts. |
| Cloudflare R2 | Needs billing activated | Media hosting, once profile photos upload. No longer needed for backups. |

---

## Production gaps that bite after launch

| # | Gap | Consequence | Effort |
|---|---|---|---|
| 1 | **No notifications in production.** `NotificationService` exists; "your seed was picked up" only fires from the mock's simulated community. | The most emotionally effective thing the app could do, absent. Needs a `notifications` table, a trigger, and polling. | 1 day |
| 2 | **No rate limiting at the edge.** Better Auth's own limits are in place; nothing in front of them. | Cloudflare WAF rules on both hostnames, free tier. | 1 hour |
| 3 | **Cloudflare bot protection fronts the API.** It 403s by user-agent — error 1010 blocked `Python-urllib` outright. The iOS UA passes today. | A WAF ruleset update could start blocking the shipped app with no code change. Add a skip rule. | 30 min |
| 4 | **Every premium gate is client-side.** Drop limit, stats range and seed lifetime live in `AppModel`; lifetime is *sent to* the server, which stores what it is told. | Trust, not enforcement. One clamp in `plant_seed`, now that `is_premium` is real. | 1 hour |
| 5 | **Mail has one provider.** The fallback chain is built and tested; `RESEND_API_KEY` is unset, so the chain has one link. The service logs `mail_single_provider` at boot. | An outage blocks new accounts entirely. | 15 min |

---

## Explicitly cut from 1.0

- **Meadow Creator and Meadow Business.** Both need a dense city first.
- **Walk-only exclusives.** The strongest idea in the product, and pointless
  without an audience.
- **Video on posts.** The composer already stores a picked video as its poster
  frame, so no video bytes exist anywhere. Real video needs transcoding,
  thumbnails, a player and a moderation surface. Add it when people ask.
- **The proximity-reveal change** (`docs/PROXIMITY-REVEAL.md`). Right idea,
  wrong month — it changes the core loop and needs real users to tune against.
- **Full-track playback.** Not possible: Meadow plays 30-second previews and
  Apple Music does not change that. Never promise it in copy.

---

## The honest read

The list that opened as four hard blockers is now one — an empty map in
Cupertino — plus a settings screen in App Store Connect and a day of media
upload work.

The risk has moved. It is no longer "will this be rejected." It is that four
half-hour tasks needing a browser and a credit card sit between a finished app
and a submission, and every one of them is easy to leave until tomorrow. The
backup key is the one that gets more expensive each day it is not stored.
