# App Review readiness tracker

Goal: Meadow 1.0 passes App Review on the first submission, and nothing in the binary or the backend risks the developer account.
Started 2026-10-19. The orchestrator (Claude, main session) owns this file; lane agents report back and the orchestrator updates the status here.

Status keys: ⬜ todo · 🟡 in progress · ✅ done (verified) · 🧑 needs the owner · ⛔ blocked

## Sources
- **T1, @MaxHirsch13:** no review prompt in onboarding; paywall shows the billed price as the biggest text; every iPhone model works; no UI bugs; demo account for review. From the replies: iPad (2.4.1, "endless spinner" rejection), paywall price matches the store, account deletion, ATT only if tracking, flagged features described in review notes, demo video.
- **T2, @vovalukashov (top worry):** new Guideline 2.5.19: "Don't include any hidden, dormant, or undocumented features… grounds for removal… and termination of your developer account." The reply was rejected for test switches left in a release build. Fix: compile them out with `#if DEBUG` and run `strings` on every archive. Reference: github.com/sinyu1012/ios-hidden-feature-audit.
- **T3, @ghumare64:** a 198-item backend checklist. Relevant to us: authz/IDOR, input validation, rate limits/brute force, secrets, headers/CSP, TLS, backups and restore tests, migrations, dependency scanning, logging.
- **T4, @brian_millot replies:** follow the guidelines; test on a bad network, no network, real devices and real payments; read the HIG; review time is unpredictable.

## Lanes (each runs in its own worktree or branch; no shared files)
| Lane | Scope | Branch | Status |
|---|---|---|---|
| A | 2.5.19 hidden/dormant features: build isolation, archive scan | build/0.3.2-review-hidden (6de037b) | ✅ |
| B | Paywall and IAP (3.1.1, 3.1.2, Schedule 2) | build/0.3.2-review-paywall (71c6a67, ebd9671) | ✅ |
| C | Review prompts, onboarding, sign-in (4.8, 5.1.1v deletion) | build/0.3.2-review-onboarding (760635a) | ✅ |
| D | Privacy: data collection, consent, manifest, labels, permissions | build/0.3.2-review-privacy (817790b) | ✅ |
| E | UGC safety (1.2): report, block, filter, contact | build/0.3.2-review-ugc (36ac20a, 24a03f2) | ✅ |
| F | Devices and robustness: all iPhones, iPad, offline/bad network, spinners, crashes | build/0.3.2-review-devices (4ec30c9) | ✅ |
| G | Backend security (sheepjet services/meadow) | sheepjet review/backend-security (f130f10, ed49fde, not shipped) | ✅ |
| H | Submission package: review notes, demo account, metadata accuracy (2.3.1), web claims | build/0.3.2-review-submission (4f5623f, 4eea6fb) | ✅ |

## Checklist
(Lanes add their own items when they report back.)

### A · Hidden features (2.5.19)
- ✅ A1 Inventory every flag, dev tool, mock, autopilot and remote switch in the Release binary
- ✅ A2 Dev-only code compiled out of Release (`#if DEBUG`), not runtime-off
- ✅ A3 Decided: the build sent to App Review is the paid-launch build (paidLaunch = true, both subscriptions attached, "Manually release this version", release about 31 Oct). TestFlight builds stay false. Owner flips the switch and runs `audit-release-binary.sh --store --archive`
- 🧑 A8 Set meadow_paid_launch_date() through a migration before review; make the demo account plus_status 'free' and add it to MEADOW_APPSTORE_SANDBOX_ACCOUNTS
- ✅ A4 Server-driven switches (e.g. `meadow_paid_launch_date`) documented for review notes, or removed
- ✅ A5 Meadow/scripts/audit-release-binary.sh (passes on Release; `--store` fails while paidLaunch is false): strings scan of the Release build with a forbidden-symbol list, wired into the release steps

### B · Paywall
- ✅ B1 The billed price is the most prominent price; trial terms are clear
- ✅ B2 Schedule 2 disclosures: renewal term, auto-renew, cancel, Terms (EULA) and Privacy links, Restore
- ✅ B3 Price shown comes from StoreKit (`displayPrice`), never hardcoded
- ✅ B4 Paywall closes easily; no dark patterns; every Meadow+ feature claimed exists
- ✅ B5 IAP complete and testable by review (StoreKit config, sandbox path)
- ⬜ B7 Show Restore/Terms/Privacy above the fold on the mini paywall sheets (optional polish)
- 🧑 B8 App Store Connect: create the monthly and yearly products in group "Meadow+" named "Meadow+ Monthly"/"Meadow+ Yearly", trial on yearly only, submit them with the build, add EULA and Privacy links to the listing
- ✅ B9 Web /terms says Meadow+ "is not on sale"; update it when selling starts (it contradicts the paywall)

### C · Prompts, onboarding, accounts
- ✅ C1 No `requestReview` during onboarding or first session; gated on positive moments
- ✅ C2 Onboarding has no forced permission walls; permission priming uses Apple-compliant copy
- ✅ C3 Sign in with Apple parity (4.8) and login only where needed
- ✅ C4 In-app account deletion works end to end (5.1.1v); the confirm button says "Delete account" now, not "Delete forever"
- ✅ C5 Confirm production meadow-auth has APPLE_TEAM_ID, APPLE_KEY_ID, APPLE_PRIVATE_KEY (a key with Sign in with Apple enabled) and the client id; without them, deletion skips Apple token revocation
- 🧑 C6 After release, delete a test Sign in with Apple account and check the log shows apple_revoked: true
- ✅ C7 Review notes explain why an account is required (→ Lane H)

### D · Privacy
- ✅ D1 PrivacyInfo.xcprivacy accurate (required-reason APIs, collected data)
- ✅ D2 Analytics consent (`analyticsEnabled = true` default?) matches 5.1.1 and the privacy label
- ✅ D3 No tracking, so no ATT; verified in SDKs
- ✅ D4 Permission purpose strings are specific (location, music, notifications)
- ✅ D5 Privacy policy and App Privacy label draft match the code (label answers in Meadow/docs/review-readiness/app-privacy-label.md)
- 🧑 D6 Enter the App Privacy label in App Store Connect
- ✅ D7 Copy the policy changes into sheepjet auth/src/legal.js (→ Lane G)
- ✅ D8 Make sure the auth request log doesn't keep song search text (→ Lane G)
- 🧑 D9 Before launch: update the policy's beta wording, set the effective date, resolve the MIN_AGE vs AgeConfirmation note
- 🧑 D10 Decide whether analytics should be opt-in (currently on by default with an off switch, disclosed)

### E · UGC
- ✅ E1 Report, block, filter, contact and terms on every UGC surface (details in docs/review-readiness/ugc.md); new slur filter before posting; blocked people are hidden from search, follow lists and profiles
- ✅ E2 Server (ed49fde, migrations 046–048): people who blocked you can't see your profile; search_profiles RPC hides blocks both ways; old comments view dropped; text filter triggers. Was: blocks must hide profiles both ways, drop the old comments view, server-side text filter (→ Lane G, G11 to G13)
- ✅ E5 App: people search uses rpc/search_profiles; MWT01 refusals roll back and show the friendly message (24a03f2). Deploy order: the sheepjet backend (ed49fde) must be live before this app build ships
- ✅ E3 Confirm MODERATION_EMAIL is set on the server (the 15-minute report digest depends on it)
- ⬜ E4 Onboarding V3 (dev-only) lets Apple sign-in skip the terms tick; fix before V3 ships

### F · Devices and robustness
- ✅ F1 Runs on the smallest and largest iPhones (SE, mini, Pro Max) with no clipped UI
- ✅ F2 iPad run (2.4.1): no endless spinners, layouts usable
- ✅ F3 No network and bad network: every spinner times out with retry
- ✅ F4 Crash and warning sweep; tests pass

### G · Backend security
- ✅ G1 Authz/IDOR on every endpoint and RPC (RLS / owner checks)
- ✅ G2 Input validation, rate limits, brute-force protection
- ✅ G3 Secrets, headers, TLS, dependency audit
- ✅ G4 Backups and restore test, migrations safe (restore on a new machine fixed with restore-roles.sql)
- ✅ G5 Apply the three privacy-text edits plus the "Meadow+ is not on sale" terms line in auth/src/legal.js (the agent's edit was refused by permissions)
- 🧑 G7 "Ship" review/backend-security (migration 045 input limits, Apple pre-account-hijack fix, upload type check, security headers), then run the 045 VALIDATE block
- 🧑 G8 Upgrade better-auth to 1.7 and nodemailer to 10 (open high-severity findings), tested on TestFlight
- 🧑 G9 Cloudflare: Always Use HTTPS plus HSTS
- 🧑 G10 Run and log a restore drill

### H · Submission
- ✅ H1 Review notes draft: every feature, flags, location-based testing tips, demo account
- ✅ H2 Demo account plus seeded content near Cupertino for reviewers
- ✅ H3 Metadata, screenshots and web claims match the build (2.3.1); no "beta" wording in the store build (2.2)
- ✅ H4 Support URL, privacy URL and contact published
- 🟡 H5 Both texts are in hand (Lane A disclosure, 329 characters; Lane E moderation summary); the orchestrator merges them into review-notes.md. Was: Fill the review-notes placeholders: the switch disclosure (waiting on Lane A); the moderation summary from Lane E is in, the orchestrator merges it
- ✅ H6 Remove "beta" from the PlusSettingsView footer (→ Lane B)
- ✅ H7 The store build must never show the "newer Meadow in TestFlight" toast (→ Lane A)
- ✅ H8 Videos picked for posts never play (→ Lane F)
- ✅ H9 Quests may name rewards that are never granted (→ Lane F)
- 🧑 H10 Create the demo account, seed Apple Park (backup first, dry run first), record the walk video, test the support email
- 🧑 H11 Deploy the Web fixes (the /meadow-plus-beta link in the app returns 404 until then)
- 🧑 H12 Release day: App Store buttons on the site, new terms and FAQ, check the scheduled X/Buffer posts (one says 5-day seeds in the present tense)
- 🧑 H13 Decide about the 18 real album covers on the website (IP risk)

### Z · Cleanup on build/0.3.2-review (✅ 34ac4d1…cb0052b; audit passes, 622 tests pass)
- ✅ Z1 Feed rows at the largest text size
- ✅ Z2 Mini paywall links visible without scrolling (was B7)
- ✅ Z3 Onboarding V3 terms agreement (was E4)
- ✅ Z4 Quest reward labels truthful
- ✅ Z5 Docs list only rewards that exist
- 🧑 Z6 Real-device checks: largest text on an SE or mini, a Pro Max, iPad sign-in on TestFlight, airplane mode at launch, posting and playing a video against the real server
- ✅ Z7 Pick option A (recommended: remove the Meadow+ skins from levels 3, 8, 18 and 25) or B (give them to everyone who reaches the level) in docs/review-readiness/quest-rewards.md; the server migration and the app's QuestLevels.skinBySlot change together
- ⬜ Z8 Later: move place lookup off the deprecated geocoder (its own change)

### Status 2026-10-19 (evening)
- ✅ C5/E3 checked on production: Apple revocation settings and MODERATION_EMAIL set; digest runs every 15 min; sandbox allowlist has 1 account, ALLOW_SANDBOX=false
- ✅ G5 legal.js privacy + terms (sheepjet a937da2); Web terms match (B9)
- ✅ Z7 option A: sheepjet 049 + app; 001-049 applied on a throwaway server container, 049/045/046_048 checks pass
- ✅ A3 decided: paid launch 2026-11-04 (sheepjet 050); review build = branch release/1.0 (paidLaunch true, version 1.0); `--store` audit passes
- 🟡 B8 App Store Connect: Meadow+ group and Yearly ($35.99, 1-week free trial) created; owner: confirm upfront availability, create Monthly, review screenshots
- 🧑 D6 App Privacy: add Coarse Location (Analytics), Device ID (App Functionality), Purchase History (App Functionality), then Publish
- 🧑 EU trader status (Business section, Account Holder)
- 🧑 Age rating: answer the new social media questions (App Information)
- 🧑 Ship order: sheepjet review/backend-security (045-050) first, then app main (build/0.3.2-review), then archive release/1.0 to App Store Connect
