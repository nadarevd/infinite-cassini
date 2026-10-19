# App Privacy label (App Store Connect answers)

Draft for 0.3.2. Derived from the app code, the privacy manifests and the
server schema in sheepjet `services/meadow`. Enter it in App Store Connect →
Meadow → App Privacy. Keep it in step with `Meadow/PrivacyInfo.xcprivacy`,
`docs/ANALYTICS.md` and the website policy (`Web/app/pages/privacy.vue`).

## Top-level answers

| Question | Answer |
|---|---|
| Do you or your third-party partners collect data from this app? | Yes |
| Is any data used to track? | No. No IDFA, no AppTrackingTransparency, no ad or attribution SDKs, no data brokers. |
| Privacy policy URL | https://plantasong.com/privacy |

## Data types

For every row: **Linked to the user: Yes. Used for tracking: No.**

| Category → Type | Purposes | What it is, and where in the code |
|---|---|---|
| Contact Info → Email Address | App Functionality | Account sign-up, Sign in with Apple (may be a relay address). Better Auth `user.email`. |
| Contact Info → Name | App Functionality | Display name, and the name Sign in with Apple shares if the person chooses. |
| Location → Precise Location | App Functionality | Coordinates sent for nearby seeds, reveal, collect, plant, posts, nearest seed. Stored for planted seeds and posts, plus one latest position per account for anti-spoofing. `LocationService`, `MeadowBackend`. |
| Location → Coarse Location | Analytics | The owner dashboard turns the signed-in session IP into a country on the server (`044_dashboard_role.sql`). Never finer than a country. |
| User Content → Photos or Videos | App Functionality | Profile photo, banner, and media attached to posts. Only photos the person picks; the app never reads the library. |
| User Content → Other User Content | App Functionality | Seeds (song, note, place name), posts, comments, likes, follows, reports, bio, website, typed location, the optional "how did you hear" answer. |
| Identifiers → User ID | App Functionality, Analytics | Account id. Attached to usage events when signed in. |
| Identifiers → Device ID | App Functionality | The APNs push token, stored per account to deliver notifications. No IDFA, no IDFV. |
| Purchases → Purchase History | App Functionality | Meadow+ StoreKit transactions (JWS with `appAccountToken`) sent to the server to unlock the membership. Apple handles payment details. |
| Usage Data → Product Interaction | Analytics | First-party events from `Analytics.swift`: event name from a fixed list, small enum or count properties, random per-launch session id, app version, iOS major version, time. No coordinates, no free text (server rejects both). Opt-out in Settings → Privacy. Deleted after 180 days. |

## Not collected (answer "No" / leave unticked)

- Health, Fitness, Financial Info (payment info stays with Apple), Sensitive Info, Contacts, Browsing History.
- Search History: song search text goes to Apple (directly or proxied by our server to answer the request) and is not stored by Meadow. OWNER: confirm the meadow-auth request log does not keep the query string of the search proxy; if it does, strip it or declare Search History. Analytics records only that a search was used, never the text.
- Audio Data, Gameplay Content, Customer Support (support is plain email outside the app).
- Advertising Data, Other Diagnostic Data, Crash Data, Performance Data: the app has no crash or metrics SDK. TestFlight crash reports are Apple's and are not part of this label.
- Phone Number, Physical Address, Other Contact Info.
- Sign-in IP address and user agent are kept with the session for security. Apple's guidance treats data used only for security and fraud prevention as part of App Functionality; the country derived from it for the dashboard is declared above as Coarse Location.

## Data that stays on the device (not "collected")

Home area for auto-plant, walking log and distance counter (only a daily
total is sent, for quests, covered by Other User Content / App Functionality),
settings, the Keychain sign-in token, cached album covers in the App Group.

## Tracking and ATT (5.1.2)

- No `NSUserTrackingUsageDescription`, and none is needed.
- `NSPrivacyTracking` is false and `NSPrivacyTrackingDomains` is empty in both
  manifests.
- No third-party SDKs in the app target (no Swift packages). Third parties are
  service providers only: Apple (Music, MapKit, push, Sign in with Apple,
  StoreKit), Cloudflare (network), Resend and Google Workspace (email),
  Vercel (website only).

## Consent approach (5.1.1)

- Location, Apple Music, notifications, photo saving: iOS permission prompts
  with specific purpose strings. "Always" location is asked only when the
  person starts auto-collect or taps "Allow while closed" in onboarding.
- Usage analytics: first-party, not shared, not used for ads, disclosed in the
  Settings footer and the policy, on by default with an opt-out toggle. This is
  implied consent under PIPEDA and legitimate interest under GDPR (see
  `docs/ANALYTICS.md`). If the owner or a reviewer prefers opt-in, flip the
  default of `analyticsEnabled` in `AppModel.Settings` to false; the label does
  not change.

## Privacy manifests

| Bundle | Collected types | Required-reason APIs |
|---|---|---|
| Meadow app | As the table above | UserDefaults `CA92.1` |
| MeadowLiveActivity | None | None (reads App Group image files only) |

Re-scan before each release:

    grep -rnE "UserDefaults|@AppStorage|creationDate|modificationDate|systemUptime|mach_absolute_time|volumeAvailableCapacity|resourceValues|activeInputModes" Meadow/Meadow Meadow/Shared Meadow/MeadowLiveActivity
