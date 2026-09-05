# Signup: your name on the record

## Direction

An editorial, music-native identity flow, not another tour. Warm paper, deep ink,
one green signature, fine record grooves, and real information becoming visible
as you type. The same record moves from the identity preview into its portrait
sleeve. The permission screen translates those circles into a personal discovery
radius, without downloading a map or presenting fictional nearby activity.

The tour, welcome screen, email/password form, and shared design tokens are not
redesigned here. The personal screens have their own reusable `SignupCanvas`.

## Research and decisions

Reviewed September 2026. AppFuel and Page Flows are **archived flow references**,
not claims about today's exact app versions. No reference artwork was imported.

| Reference | Observation / application |
| --- | --- |
| [Airbnb signup, AppFuel](https://theappfuel.com/examples/airbnb_onboarding) | Persistent field labels, inline rules, high-contrast actions and plain-language explanations. Borrow the hierarchy, not Airbnb's fields or branding. |
| [Airbnb iOS, Page Flows](https://pageflows.com/post/ios/onboarding/airbnb/) | Public previews corroborate a restrained credential flow. The remaining sequence is paywalled; it was not treated as reviewed evidence. |
| [Headspace onboarding, AppFuel](https://theappfuel.com/examples/headspace_onboarding) | Illustration carries the brand; notification requests are connected to a concrete use. Meadow's record and radius are original, lightweight SwiftUI geometry. |
| [Apple: Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding) | Brief, interactive, optional where possible. Keep a useful default portrait; no forced personalization or artificial delays. |
| [Apple: Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy) | Ask in context, describe the use, respect system decisions. This is an optional setup overview, not an imitation system alert. Request controls open the real iOS choice; denied access offers Settings, not a repeated “Allow” request. |
| [NN/g: Onboarding vs. contextual help](https://www.nngroup.com/articles/onboarding-tutorials/) | Keep help beside the task rather than adding another tutorial to memorize. |

## Interaction contract

- **Identity:** A live name/handle preview. Suggestions follow every name edit
  until the person explicitly edits the handle. A recovery action restores the
  suggestion. Labels remain visible; keyboard Next moves to the handle; Continue
  validates the same policy as final save. Names retain international characters.
- **Photo:** Choose and “Keep my initials” remain in the fixed footer. Native
  Photos selection grants access only to the chosen item. Decode to at most
  1600 px off the main actor, then reuse Meadow's circular pan/zoom cropper.
  Cancel preserves the previous avatar. The same image can be reselected.
  Replacement, removal, loading and recoverable import errors are supported.
- **Permissions:** Real Core Location and UserNotifications state, not a stored
  boolean posing as OS permission. Notification authorization and Meadow's
  delivery preference remain separate. Returning from Settings refreshes state.
  Restricted/global-location-disabled states have specific explanations. Neither
  permission is required to complete signup. No unsupported expiry/push promises.
- **Save:** The coordinator retains the draft. Failed profile/photo saves do not
  mark onboarding complete. Retrying after account creation reuses the authenticated
  session rather than creating the account twice. The existing profile-editor API
  is unchanged; `saveOnboardingProfile` propagates failures to signup.

## Accessibility and scope

Scaled headlines and semantic text styles; scrolling for small/large layouts;
44 pt or larger controls; explicit field labels and progress announcements;
decorative geometry hidden from VoiceOver; status expressed with words and icons,
not just color. Reduce Motion disables the record's matched transition and signup
wait animation. High-contrast ink actions work in both appearances.

The initials/photo, permission-denial and back-navigation paths were exercised
with native UI automation on iPhone 17 Pro / iOS 26.5 in light and dark appearances.
The full photo/crop/save journey also passed in dark mode at the largest standard
Dynamic Type size. Avatar file persistence was checked in the simulator container.
See [the testing guide](../../Tests/README.md).

### Still requires integration/device QA

- Live Better Auth/PostgREST failure injection, including duplicate handles and
  a successful account creation followed by a failed profile save.
- There is no handle-availability endpoint in the current backend protocol.
  The UI deliberately does **not** show a misleading “available” checkmark.
- The app currently injects `LocalProfileMediaStore`, including when the remote
  backend is selected. Wiring remote media storage is a separate existing task.
- VoiceOver on a physical device, maximum accessibility sizes, landscape/iPad,
  reduced-motion transitions, Screen Time restrictions, approximate location,
  provisional notifications, and offline iCloud photo failures.
- No claim that signup drafts survive terminating the app; like the previous
  coordinator, draft data lives in memory until completion.

Each personal screen has an interactive Xcode preview. No new library, copied
design asset, authentication bypass, or launch-time permission prompt was added.