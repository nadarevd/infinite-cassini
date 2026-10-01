# Signup checks

These checks are deliberately outside the app's synchronized source folder.
The UI runner is a separate project, so adding tests does not modify the main
project or interfere with parallel work on the tour.

## Identity policy (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Views/Onboarding/SignupIdentity.swift Meadow/Tests/SignupIdentityChecks.swift -o /tmp/meadow-signup-identity-checks
/tmp/meadow-signup-identity-checks
```

17 checks: whitespace, Unicode, handle normalization, length limits, invalid
identity rejection, initials, and valid input.

## Collect rule (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Models/Seed.swift Meadow/Meadow/Models/SeedReach.swift Meadow/Meadow/Models/MusicTrack.swift Meadow/Meadow/Models/UserProfile.swift Meadow/Tests/SeedReachChecks.swift -o /tmp/meadow-seed-reach-checks
/tmp/meadow-seed-reach-checks
```

52 checks over `Seed.reach(from:viewer:now:)` and
`Seed.visibility(from:viewer:)`: the 50 m radius from both
sides, the expiry boundary either side of the second, a missing GPS fix, your
own seed, an already-collected seed, and the precedence between them when
several apply. Also `isSettled` (which verdicts a screen must state rather
than offer as a button), the distance a verdict is allowed to quote, and that
`Seed.isExpired(at:)` draws the boundary in the same place `reach` does.
The distance tiers (150 m mystery, 80 m revealed, 50 m collect) and their
order, the 80 m boundary from both sides, own and collected seeds always
revealed, and a withheld copy (`MusicTrack.withheld`) staying a mystery until
it is refetched.

`now` is a parameter of `reach` and of `isExpired(at:)`, which is what makes
the expiry cases constructible; nothing here reads the wall clock.

## Apple Music planting match (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Models/Seed.swift Meadow/Meadow/Models/SeedReach.swift Meadow/Meadow/Models/MusicTrack.swift Meadow/Meadow/Models/UserProfile.swift Meadow/Meadow/Models/PlantingMatch.swift Meadow/Tests/PlantingMatchChecks.swift -o /tmp/meadow-planting-match-checks
/tmp/meadow-planting-match-checks
```

11 checks over `Seed.nearestPlanting(of:in:from:now:)`, which decides whether
a song playing in the Music app opens one of your seeds (three sizes) or offers
to plant it (two): the store id must match exactly, expired plantings are
skipped even when nearest, the nearest live planting wins, and with no GPS fix
the newest one does. `AppModel.nearestPlanting(of:)` is a thin call into it.

## Notification collapse (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Models/Seed.swift Meadow/Meadow/Models/MusicTrack.swift Meadow/Meadow/Models/UserProfile.swift Meadow/Meadow/Models/Activity.swift Meadow/Meadow/Models/Place.swift Meadow/Meadow/Models/MeadowNotification.swift Meadow/Tests/NotificationCollapseChecks.swift -o /tmp/meadow-notification-checks
/tmp/meadow-notification-checks
```

28 checks over `MeadowNotification`: which events fold into one row and which
stay apart, what absorbing one does to the count, the actor window and the
repeat actor, and the sentence each row produces — including the singular
"and 1 other".

The collapse rule is "one row per subject, not per event", so the row's `id`
is derived from `kind` + `subject` and nothing else. Anything that varies per
event leaking into it would silently turn the inbox back into a log.

## Like and comment milestones (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Models/Milestone.swift Meadow/Tests/MilestoneChecks.swift -o /tmp/meadow-milestone-checks
/tmp/meadow-milestone-checks
```

333 checks over `Milestone`: the ladder is 1, 2, 3, 5, 10, 20, 50, 100, 250
and ascending, `shouldNotify(count:)` for every count from 0 to 300, likes 1
to 25 notifying only at 1, 2, 3, 5, 10 and 20, and the copy at each rung
(the 20 "picking up traction" case, "hit N likes" from 50 up, nothing off the
ladder).

The server's copy of the ladder is the `-- milestone-ladder` line in
`docs/sql/004_milestones.sql`, and it is the one that decides what a real
inbox gets. The check reads that line and fails if it differs from
`Milestone.thresholds`, so moving one without the other breaks here.

## Artwork palette (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc Meadow/Meadow/Design/PaletteExtractor.swift Meadow/Tests/ArtworkPaletteChecks.swift -o /tmp/meadow-palette-checks
/tmp/meadow-palette-checks
```

32 checks over `PaletteExtractor`: the sRGB/OKLab round trip and gamut
mapping, that the same image (and the same k-means run) gives exactly the same
answer twice, that half red and half blue yields both, that a small vivid logo
on a grey field still makes the cut, that flat grey, black and white covers
come out as distinct tinted colours inside the lightness band white text reads
on, and that near-transparent pixels are ignored.

The extractor is compiled on its own because it is pure arithmetic over a
`CGImage`. `ArtworkPalette.swift` (SwiftUI colours, the cache, the artwork
fetch) is a thin layer over it and is not part of this check.

## Native UI regression

Use a **dedicated fresh simulator**, not one containing a real account. The test
uses the default local backend and a fictional email; it does not contact an auth
server. A fresh install is required for every run because the test completes
onboarding and changes OS permission decisions.

1. Build and install the Meadow simulator app.
2. Add at least one image to that simulator's Photos library.
3. Run the separate `SignupUIChecks` scheme against the same device.

Example, replacing `SIMULATOR_UDID` with the dedicated simulator's identifier:

```sh
xcodebuild -project Meadow/Meadow.xcodeproj -scheme Meadow -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/meadow-signup-build CODE_SIGNING_ALLOWED=NO build
xcrun simctl install SIMULATOR_UDID /tmp/meadow-signup-build/Build/Products/Debug-iphonesimulator/Meadow.app
xcrun simctl addmedia SIMULATOR_UDID Meadow/Meadow/Assets.xcassets/OnboardingHero.imageset/hero.jpg
xcodebuild -project Meadow/Tests/SignupUIChecks.xcodeproj -scheme SignupUIChecks -destination 'platform=iOS Simulator,id=SIMULATOR_UDID' -derivedDataPath /tmp/meadow-signup-ui -resultBundlePath /tmp/meadow-signup-results CODE_SIGNING_ALLOWED=NO test
```

Use a new result bundle path per run. For repeat runs, uninstall **only the test
installation** and reinstall; reset its OS permissions before testing again.
Do not reset or erase a developer's working simulator.

The journey verifies:

- No unsolicited location alert before the permission screen.
- Generated handles keep following the name; edited handles stop following it.
- Required-field gating and backward navigation retain the draft.
- Native picker cancellation and continuing with initials.
- Photo decoding, crop cancellation, same-image reselection, confirmation,
  removal, another selection, and final save.
- Denying both OS permissions offers Settings and still allows completion.
- Screenshots are retained as XCTest attachments for review.

The Photos grid uses virtual accessibility elements on iOS 26. Its default
`tap()` can report an invalid hit point even when the element is visible. The
test taps the **reported element's center**, never a fixed screen coordinate.

For appearance/text checks, set the dedicated simulator's appearance or content
size with `simctl ui` before running. Verified with Xcode 26.6, iOS 26.5, iPhone
17 Pro; light, dark, and dark with `extra-extra-extra-large` text. These are UI
regressions against the local backend, not remote-server integration tests.

## Song search (macOS, no simulator)

From the repository root:

```sh
xcrun swiftc -parse-as-library Meadow/Meadow/Models/MusicTrack.swift Meadow/Meadow/Services/MusicCatalog.swift Meadow/Meadow/Views/Explore/SongSearch/SongRanking.swift Meadow/Meadow/Views/Explore/SongSearch/SongSearchPhase.swift Meadow/Meadow/Views/Explore/SongSearch/SongSearchModel.swift Meadow/Tests/SongSearchChecks.swift -o /tmp/meadow-song-search-checks
/tmp/meadow-song-search-checks
```

21 checks over the planting sheet's search, against a stub catalog: genre
ranking is stable and only nudges catalog order; a result set splits into a
top result and the rest; queries under 2 characters or blank stay idle; a real
query shows skeletons at once, then results, no results, or a failure; a late
answer to an older query never replaces a newer one; and shelves that fail are
simply absent.
