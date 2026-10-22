# Auto-plant device test

Proves on a real iPhone that Meadow+ background auto-plant plants the Apple
Music song that is playing while Meadow is in the background or the phone is
locked. Two procedures: (A) at the desk with a simulated walk, (B) a real
pocket walk.

## What has to be true for a background plant

These are `AutoPlantRule.BackgroundWatch` (holds location) and
`AutoPlantRule.Conditions` plus `decide` (plants):

1. Auto-plant is on in Settings, with Apple Music shown in the player.
2. Music access granted (Settings › Meadow › Media & Apple Music).
3. Meadow+ (StoreKit or server membership) and the Background auto-plant switch on.
4. Location set to Always, with Precise Location on.
5. A Home zone is set, and the walk is outside it.
6. Fewer than 20 background plants today.
7. A catalogue song (not a library-only upload) has played for 30 s (or half
   a short song), and the same song is not already planted by you nearby.
8. A location fix arrives after that point. In the background only a fix can
   plant, and the fix is where the seed goes.

When 1 to 6 hold and Meadow leaves the screen, the blue location pill shows.
No pill means a gate is closed: open the diagnostics screen to see which.

## Real seeds warning

Debug builds talk to the real Meadow server. Every seed planted in this test
is a real public seed on the signed-in account and counts toward its limits.
Ways to undo:

- Each background plant raises a notification with Undo. Undo works for 15
  minutes after planting (`Seed.undoPlantWindow`, server `unplant_seed`).
- In the foreground the planted toast has Undo, same window.
- Better: run the test signed in to a separate test account with Meadow+
  (or the Debug "Meadow+ as" picker in Settings › Developer, which unlocks
  the switch on a Debug build), so nothing lands on the owner's own garden.

The simulated walk (A) plants on Queen Street West, Toronto, a public place.
Undo those seeds afterwards unless you want them to stay.

## Diagnostics (Debug builds only)

Settings › Developer › Auto-plant diagnostics. Compiled only with `#if DEBUG`
(`State/AutoPlantDiagnostics.swift`), so Release and the release audit never
see it.

- **Gates now**: each gate from the list above, green or red, and whether
  background location is held.
- **Log**, newest first. Each line is `time [app state] kind: text`, where the
  app state is `active`, `inactive` or `background`, plus `, locked` while the
  phone is locked (data protection on, needs a passcode). Kinds:
  - `session`: `=== background session started (autoPlant)` / `ended (…)`
  - `fix`: every location fix with its accuracy and whether a background
    session was running
  - `music`: what the Music app is playing and how far in (on change, and
    every 30 s)
  - `gate`: whether auto-plant may look right now; when closed, which input
    closed it (on change)
  - `decision`: `plant <id>` or `skipped (notYet | atHome | noLocation |
    plantedNearby | alreadyHandled | notPlaying | …)`
  - `plant`: `PLANTED <title> / <artist> background=true`, or the reason the
    plant call failed (server limit, imprecise fix …)
- Share button exports the log file; Clear starts over.
- The same lines persist in the app container at
  `Library/Caches/autoplant-diagnostics.log`, so a run survives the app being
  killed, and can be pulled to the Mac with
  `scripts/autoplant-device-test/run-walk.sh <device> pull`.

### Console.app

Connect the phone, select it in Console.app, press Start, and filter:

- `subsystem:com.dnadarevic.Meadow category:auto-plant` (the `diag …` lines
  above, plus `auto-plant: plant(...)`)
- `subsystem:com.dnadarevic.Meadow category:location`
  (`beginBackgroundSession autoPlant`, `allowsBackgroundLocationUpdates=true`,
  `showsBackgroundLocationIndicator=true`, `fix acc=… session=true`,
  `didEnterBackground`)

Turn on Action › Include Info Messages and Include Debug Messages.

Without Console.app open during the run, pull the file afterwards instead.

## Setup (both procedures)

1. Install the Debug build from this branch with Xcode (Run once on the
   phone, then stop). It must be a Debug build for the diagnostics screen.
2. Sign in (preferably the test account). Confirm Meadow+ is active.
3. Settings: Auto-plant on (grant Music access and notifications), Background
   auto-plant on, accept the "Always" upgrade (or Settings app › Meadow ›
   Location › Always, Precise on).
4. Set the Home zone. For (A) any home away from downtown Toronto works; the
   route never enters it. For (B) set it at home and start the walk outside it.
5. Open Settings › Developer › Auto-plant diagnostics: every gate green. Tap
   Clear.

## (A) Desk test with a simulated walk

Needs the phone connected to the Mac (cable or same network), Developer Mode
on, Xcode 27. No debugger is needed: `devicectl` moves the phone's real
CoreLocation feed, so Meadow sees ordinary fixes, foreground or background.

Route: `scripts/autoplant-device-test/queen-west-walk.json`, Queen St W from
Spadina to Yonge, 1.45 km at 1.6 m/s, a fix every 5 s, about 15 minutes.
`queen-west-walk.gpx` is the same walk for Xcode's Simulate Location (Debug
› Simulate Location › Add GPX File) if you prefer running under the debugger.

1. Find the device: `xcrun devicectl list devices`.
2. Put the phone at the start before backgrounding:
   `xcrun devicectl device simulate location coordinate --device <device> --latitude 43.6487 --longitude -79.3963`
3. Open Meadow, check gates. Start a catalogue song in Apple Music.
4. Swipe Meadow away to the Home Screen (do not force-quit it). The blue
   location pill should show. Lock the phone.
5. From `Meadow/`: `scripts/autoplant-device-test/run-walk.sh <device>`
6. Wait at least 2 minutes (30 s of a song plus a fix). Let songs change
   naturally; each new song can plant once it has played 30 s.
7. After the walk (or to stop early):
   `scripts/autoplant-device-test/run-walk.sh <device> clear`
8. Optional: `scripts/autoplant-device-test/run-walk.sh <device> pull` to copy
   the diagnostics log to the Mac. Then unlock, open Meadow, read the
   diagnostics screen, and Undo test seeds from their notifications within 15
   minutes.

## (B) Real pocket walk

1. Setup above, at home. Start a song in Apple Music, background Meadow, lock
   the phone, pocket it.
2. Walk out of the Home zone and keep walking at least 10 minutes, so two or
   three songs play outside it.
3. Expect a notification per plant (the third on a walk folds them).
4. Back home, open the diagnostics screen and compare.

## Pass / fail

Pass when the log shows, in order, with the app state `background, locked`:

1. `session: === background session started (autoPlant)`
2. `fix` lines continuing every few seconds while locked (session=yes,
   accuracy under 50 m)
3. `music: now playing: <song> at Ns` lines advancing
4. `decision: plant <id>` followed by `plant: PLANTED <song> … background=true`
   within about 35 s of a song starting outside home
5. A local notification for the plant, and the seed on the map at a point on
   the route

Fail, and what it points at:

- No session line: a gate is red (see Gates now), or Meadow was force-quit.
- Session but fixes stop once locked: background location not delivering
  (check Console `allowsBackgroundLocationUpdates=true`, auth=3 for Always).
- Fixes but no music lines: the system player is unreadable in the background.
- `gate closed: … bgLocation=false`: no session at the moment of the fix.
- `decision: skipped (noLocation)`: fix too rough (Precise off or acc > 50 m).
- `decision: skipped (atHome)`: the route is inside the Home zone.
- `decision: skipped (noStoreID)`: a library-only song; play a catalogue song.
- `plant failed: …`: the server refused (limits, network): the text says why.
