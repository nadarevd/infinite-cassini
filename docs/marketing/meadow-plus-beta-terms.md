# Meadow+ for early testers (DRAFT)

**Status: draft for owner review, and ideally a lawyer's review, before it is published. Not in force. Nothing here has been published.**

Proposed URL: https://www.plantasong.com/meadow-plus-beta

---

## The promise

Everyone who joins before paid launch keeps Meadow+ for as long as Meadow offers it.

## What that means

**Who qualifies.** Anyone who creates a Meadow account during the public beta, before the day Meadow+ first goes on sale ("paid launch"). We will announce the paid launch date on this page at least 14 days ahead. Your account creation date in our records decides it.

**What you get.** Meadow+ as it exists at any given time, at no charge, on the account you created during the beta. You will never be asked to pay for it on that account.

**For how long.** For as long as Meadow offers Meadow+ to anyone. If Meadow+ is discontinued, or Meadow shuts down, the promise ends with it. We will give at least 30 days' notice before either happens.

**What can change.** The features in Meadow+ may change over time, for everyone, paying or not. During the beta, every account already has Meadow+ and nothing is sold.

**What it does not cover.**
- Accounts created on or after paid launch.
- Transferring Meadow+ to another account. It stays with the account that qualified.
- Accounts suspended or removed for breaking Meadow's terms of use or community rules.
- Any separate paid add-ons Meadow may sell in future (for example, individual marker skins), unless we say they are part of Meadow+.

**If you delete your account,** the promise ends for that account and cannot be restored on a new one.

**Questions:** [OWNER: contact email]

Last updated: [DATE]

---

## Notes for the owner (do not publish)

- Paid launch is planned for around 31 October 2026. This page promises the date "at least 14 days ahead", which means announcing by about 17 October 2026, or moving the launch.
- How and when Founding status is assigned after paid launch is pending an owner decision. Don't add a member-number cap (21 is only today's account count).
- Sheepjet 038 keeps the grant open with no end date until the owner sets `meadow_paid_launch_date()` (one function, changed in a later migration once the date is announced). Until 038 is deployed, production still closes the grant on 2026-11-04.
- 038 clears the `review_by` dates (they never expired anything) and its notes say the grants are permanent. 026's "Ending the grant" queries must never be run for qualifying accounts while Meadow+ is offered.
- The 14-day and 30-day notice periods are suggestions. Pick numbers you can keep.
- Canadian Competition Act and US FTC rules make vague "free for life" claims risky. This page exists so every post can link to the exact terms. Posts use only the one-sentence promise and link here.
- Meadow is run by an individual, not a registered business (`Meadow/Meadow/App/BetaMode.swift`). A lawyer should check who "we" is and whether the promise survives a change of owner (e.g. if Meadow is sold).
