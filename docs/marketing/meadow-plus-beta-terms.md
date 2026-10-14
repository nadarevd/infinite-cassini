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

**What can change.** The features in Meadow+ may change over time, for everyone, paying or not. Today Meadow+ is not switched on in the app at all, so there is nothing to see yet.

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

- The server today grants Meadow+ only to accounts created before **2026-11-04** (`meadow_tester_grant_window_end()` in sheepjet `026_unlimited_planting_and_tester_pro.sql`). For this promise to be true, move that date to the paid launch date, and keep moving it until then. Otherwise people who join between 2026-11-04 and paid launch would not get what was promised.
- 026 records each grant in `meadow_tester_grants` with a `review_by` date and its notes include queries for ending the grant. Under this promise those must never be run for qualifying accounts while Meadow+ is offered. Consider changing the note in 026 so nobody runs them by mistake.
- The 14-day and 30-day notice periods are suggestions. Pick numbers you can keep.
- Canadian Competition Act and US FTC rules make vague "free for life" claims risky. This page exists so every post can link to the exact terms. Posts use only the one-sentence promise and link here.
- Meadow is run by an individual, not a registered business (`Meadow/Meadow/App/BetaMode.swift`). A lawyer should check who "we" is and whether the promise survives a change of owner (e.g. if Meadow is sold).
