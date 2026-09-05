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