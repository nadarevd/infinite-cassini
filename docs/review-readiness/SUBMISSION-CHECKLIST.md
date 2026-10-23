# Meadow 1.0 submission checklist

Nothing ships (TestFlight 0.3.2 or the App Store 1.0 review build) until every line is ✅.
Sources: four tweets (2.5.19 hidden features, paywall, review prompts, devices, backend security), lanes A–H, three independent audits (2026-10-19), and an App Store Connect walk-through.
Keys: ✅ done and verified · 🟡 in progress · ⬜ to do (Claude) · 🧑 owner

## Already verified
- ✅ Hidden features (2.5.19): dev tools, mocks, test switches compiled out; `audit-release-binary.sh --store` passes on release/1.0
- ✅ Export compliance, version/build match, icon (no alpha), privacy manifests = App Store label (10 types, none tracking), no ATS exceptions, no private API, 0 build errors
- ✅ Product IDs, StoreKit prices, renewal/cancel terms, Terms (EULA)/Privacy/Restore on every paywall, close button, load-failure state
- ✅ No review prompts; Sign in with Apple + email (4.8); account deletion with Apple token revocation (5.1.1v)
- ✅ UGC (1.2): report/mute/block everywhere, slur filter in app and server, blocks hide profiles both ways, contact email, terms acceptance
- ✅ Backend shipped: input limits, Apple account-link guard, upload checks, security headers, privacy/terms text, quest skins, paid launch 2026-11-04
- ✅ ASC: subscriptions complete (Monthly $4.99, Yearly $35.99 + 1-week trial, screenshots, group name), privacy label published, age rating 13+, server notification URLs (meadow-auth), app Free, 148 countries (EU out), demo login, contact, manual release
- ✅ Demo account @appreview is free and sandbox-allowlisted; 7 live seeds within 3 km of Apple Park (until 8–18 Nov)

## To fix before shipping
### App (both 0.3.2 and 1.0): fixed on build/0.3.2-review (merge c6a3041), release/1.0 rebased; verified 2026-10-20: release/1.0 626 tests pass (37 StoreKit purchase tests ran), store audit passes, no prompt on fresh install, no beta/TestFlight strings
- ✅ F1 Location prompt appears on first launch (CLBackgroundActivitySession in LocationService init) [5.1.1] FAIL
- ✅ F2 Invite card shows plantasong.com/beta → TestFlight beta page [2.2] FAIL
- ✅ F3 "Newer Meadow ready in TestFlight" toast can reach App Review (sandbox) → never in a paidLaunch build [2.2]
- ✅ F4 Paywall: "free" leads the price line; put the billed price first [3.1.2]
- ✅ F5 Purchase completes but server refuses → app celebrates / swallows errors; show a clear error [2.1]
- ✅ F6 Free limits shown ("3 a day · 10 a week") vs server enforcing none before 4 Nov: make the app truthful [2.3.1]
- ✅ F7 "Comments on repeat songs are coming soon." string [2.1]
- ✅ F8 Code coverage on in Release; turn off and make the audit script fail on __llvm_prf
- ✅ F9 Delete stale Meadow/Meadow.entitlements at the project root
### Website (deploys with main; the reviewer opens these)
- ✅ W1 /terms, /privacy: no "public beta, nothing to buy", no "Meadow+ not available" [2.3, 3.1.2]
- ✅ W2 /pricing, FAQ, hero, footer, JSON-LD: nothing that contradicts a paid App Store app; stay true before and after release
- ✅ W3 /meadow-plus-beta redirect + #meadow-plus terms anchor live
### Review notes and listing
- ✅ N1 Review notes paths: "Feed (tab 3)", "Settings > Membership > Meadow+ > See Meadow+", Plant = "+ button at the bottom right (Plant a seed)", auto-collect toggle name + map button
- ✅ N2 Notes: free limits start 4 Nov; accounts made before then are complimentary Founding; use the demo account to test purchase
- ✅ N3 Description: mark playlist export as Meadow+, add subscription terms + Terms of Use (EULA) and Privacy links [2.3.2, 3.1.2]
- ✅ N4 Support URL → https://www.plantasong.com/resources
- ✅ N5 iPhone screenshots: 2 uploaded (map, paywall), which meets the minimum
- 🧑 N6 Custom product page art: header/search-results asset (5244x2950 or 3840x1646), screenshots (1206x2622 for 6.3"), optional app previews (886x1920 video). Must show the app in use (2.3.3); no "beta"/TestFlight; prices only if they match.
### Owner
- ✅ O1 Paid Apps Agreement ACTIVE 2026-10-20 (was BLOCKER, 2.1b: without it nothing can be bought, not even in review). Needs all three:
  - ✅ O1a Canada GST/HST form: CRA registration done 2026-10-20 (BN 779079649, RT0001, annual). Enter both in the Apple form, Certify & Submit
  - ✅ O1b U.S. tax form W-8BEN
  - ✅ O1c Banking
  - ✅ O1d Compliance: Part XX of the Income Tax Act, Active 2026-10-20 (no personal services)
- ✅ O2 Content Rights: "Yes, this app has the necessary rights to its third-party content" (2026-10-20)
- ✅ O3 Tester notes approved; 0.3.2 shipped (main a84ad77, 2026-10-20); website live with the new terms/privacy/pricing, /meadow-plus-beta redirects
- 🧑 O4 Real-device checks (see list in chat)
- 🧑 O5 Archive release/1.0, run audit `--store --archive`, confirm aps-environment = production in the IPA, attach both subscriptions, Add for Review
- 🧑 O6 Keep latest_app_version ≤ 1.0 while 1.0 is in review
