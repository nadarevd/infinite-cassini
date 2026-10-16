# Meadow code conventions

The engineer owns this file. **When you set or discover a convention, add it
here in the same change.** Read the code before trusting this file; if they
disagree, the code wins and you fix this file.

## Shape

- SwiftUI, iOS 26, `@Observable` state, `@MainActor` UI types.
- `AppModel` (`State/AppModel.swift`) owns app state. Screens read it from the
  environment and do not own business logic.
- `MeadowBackend` is the data protocol. `PostgRESTBackend` is the real server,
  `MockBackend` the demo world. Every feature works against both.
- Auth is `BetterAuthClient` in `Services/MeadowAuth.swift`.
- Design tokens live in `Design/DesignSystem.swift` (`Meadow.*`). Never
  hardcode a colour, spacing or radius that a token covers. Shared controls
  live in `Design/Components/` (`MeadowField`, `MeadowButton`, ...).

## Shared list state

- A post exists by value in many lists (feed, profile lanes, search, an open
  thread). A change to it is announced once: reactions as
  `ActivityReactionChange`, everything else (create, delete, pin, reply) as
  `PostChange` from `AppModel.posts` (`PostActions`). Each list folds it in
  with `PostTimeline.apply`, which is pure and unit-tested. Never refetch a
  list to show your own change, and never reach into another screen's store.
- Post actions are optimistic: announce, write, and on failure announce the
  rollback and show a toast. Pass the write in as a closure so tests can fail it.
- A name with badges is `UserBadges` (official, curator, member, then the
  quest rank badge, in that order); a post's first line is `UserNameLine`.

## Quests

- The server (028) is the source of truth for quest progress, XP, levels,
  badge tiers and skin rewards. The rules are mirrored once in
  `Models/QuestRules.swift` and `QuestLedger` (the mock's ledger); change
  one, change both, and `QuestRulesTests` pins the SQL checks' numbers.
- `QuestCenter` owns the board. A backend without 028 throws
  `MeadowBackendError.unsupported`, and the app shows its own weekly board
  with nothing claimable (`QuestBoard.grantsRewards == false`). Nothing may
  name a reward unless `grantsRewards` is true.
- Skins are granted as reward slots (`level-3`, `quest-walk-2000`). The
  slot-to-skin mapping lives in one table on the server
  (`quest_skin_slots`); the app never maps slots to skins itself.

## Uploads

- A photo leaves the device only as `UIImage.strippedJPEG(quality:)`
  (`Services/StrippedJPEG.swift`): no GPS, camera or capture time. Never
  upload `jpegData` or the picker's original bytes. Video goes through
  `metadataItemFilter = .forSharing()`.

## Comments

- Comments explain **why**, in full sentences, in the voice of the existing
  files. They record the bug or decision that made the code look this way.
- No comment that restates the code.

## Errors

- Never swallow an error with `try?` where the user expects a result. Use a
  failure state with retry, or a toast for background work.
- Server text reaches people only through `humanReadable` (PostgREST) or the
  auth error mapping. Meadow's own `MW…` SQLSTATEs carry human messages.
- Debug detail (hosts, status codes) appears only in `#if DEBUG`.

## Server writes

- Clients write through column grants or `SECURITY DEFINER` RPCs. New
  functions revoke `EXECUTE` from `public` and grant only what is needed.
- Every migration is idempotent, transactional, numbered, and has a rollback
  comment. Test it on a throwaway stack (`sql-tests/`).

## UI

- Sheets and dialogs attach to the control that opens them, not to a whole
  list (iOS 26 anchors them to their source).
- Never present one dialog from another dialog's action. Set a flag, and
  present after the first one dismisses.
- Text fields in forms: `MeadowField`, return key moves to the next field,
  no keyboard toolbar, swipe down dismisses (`.scrollDismissesKeyboard`).
- Green action text ("Show all", "Try again") is `Meadow.link`, the
  design's `label/link`; the Quests surfaces use `Meadow.Quest.*`.
- Placeholders with addresses or URLs use `Text(verbatim:)`; a string key is
  Markdown and renders links blue.
- A Figma point size that is not a text style uses `.scaledFont(size,
  weight:, relativeTo:)` (`Design/ScaledFont.swift`), never
  `.font(.system(size:))`, so it follows Dynamic Type. Fixed-height
  containers cap it with `.dynamicTypeSize(...)`: the player at AX2, the
  tab bar accessory's pill at xxLarge.
- Scroll-driven UI publishes only the state that changes what is drawn (a
  collapsed boolean), never the raw offset every frame.
- Content in `tabViewBottomAccessory` is rebuilt by the system when it is
  touched or moves between placements: keep its state (colours, frames) in the
  model, never in `@State`, and present sheets from outside it. A live drag
  lives in its own `@Observable` (`PlayerDrag`) read only by the view that
  moves, so the views around it do not re-render every frame.

- The generated sky (welcome, Meadow+ paywalls) is one view, `SkyBackdrop`
  (`Design/Components/SkyBackdrop.swift`): coordinates in the 402 × 600
  raster's points, markers and wisps as data (`SkyMarkers`), anything else
  floating passed in. Never copy the raster, petals or wisps into a screen.
  The sky paywalls' colours are `Meadow.PlusSky.*`; green fills only their CTA.

## Map markers

- A marker is `MarkerView`: one silhouette (`MarkerGeometry`, Figma
  `Meadow/Markers` · 01), a skin, the seed's `MarkerState` and selection.
  Skin and state never mix: state is only scale, opacity and badges.
- Skins are data, not views: a new skin is an entry in
  `Design/Marker/MarkerSkins.json` (plus decoration PDFs). No protocol or
  switch per skin. Skin IDs are a published contract (quests grant them, 029
  stores them): a rename needs a server migration (as 031 did) and an entry
  in `MarkerSkin.legacy`, so old IDs still decode. `MarkerTests.publishedIDs`
  guards the list.
- A skin that differs by shape says so in data: `squareChassis` and
  `artworkInset` (circle only), never a branch on the skin ID.
- Static chassis layers render once per skin, shape and scale into
  `MarkerChassisCache`; only glass backdrops and artwork draw live.
- Skin motion plays once on select, only on the selected marker, one at a
  time on screen (`MarkerMotionStage`), and never with Reduce Motion, in Low
  Power Mode or in the background (`MarkerMotion`).
- Play-once keyframes use `keyframeAnimator(initialValue:trigger:)` with a
  trigger flipped in `onAppear`, in a view built only while it plays.
  `repeating: false` never plays: it pins the first frame.

- Lifecycle beats (enter, leave, expire, planted, collected; boards 12–13)
  come only from data diffs: `AppModel.nearbySeeds` and the genre filter
  report every change to `MarkerBeats`, and the pure `MarkerLifecycle`
  decides what plays. Pans and zooms change no seeds, so they never animate a
  marker. A marker draws its beat through `MarkerBeatPlayer`, whose timeline
  is paused at rest; the frame is a pure function of time (`MarkerBeatFrame`).
  A skin may declare its own beats later as `lifecycle` in `MarkerSkins.json`
  (a `MarkerLifecycleStyle` case), never as a branch on the skin ID.

## Map engagement (seed compass, rustle)

- The compass's state, needle maths, VoiceOver text and tap framing live in
  `SeedCompass`; the rustle's cadence, pause rules, placement and keyframes in
  `Rustle`. Views only draw.
- Values that change every frame of a map gesture (heading) go through
  `MapLiveCamera`, read only by the leaf view that shows them (the needle).
- Ambient map motion draws in one `Canvas` per tuft inside a
  `TimelineView(.animation(paused:))` that is paused at rest, and does not
  take `MarkerMotionStage`, so it never stops a marker's select motion.
- Which rustle patches mount and gust (on screen, merged when they would
  overlap, at most `RustlePatches.maxAnimating` gusting) is decided in
  `RustlePatches` from the settled camera region, never per frame.
- An RPC the app can ship before (a decoration like `seed_areas`) maps
  PostgREST's missing-function codes to `MeadowBackendError.unsupported`
  and falls back silently; other refusals keep the last good answer.

## Mystery funnel (07)

- Visibility is data, never distance: `Seed.visibility(viewer:)` reads
  `isRevealedToMe` (036's `is_revealed`, or `RevealedSeeds` on an older
  server). The bands and hysteresis live in `MysteryFunnel`; reveals are
  asked per seed (`reveal_seed`) from `AppModel+Funnel`, never by a refetch.
- A seed with `MusicTrack.withheld` never reaches the player
  (`SeedPlayer.open` refuses it), the garden or auto-collect; a mystery opens
  `MysterySeedCard`.

## SQLSTATEs

- A feature that may be built alongside other numbered work takes its own
  letter (`MWS01` for marker skins) rather than the next `MW0xx`, so two
  branches cannot hand out the same code.

## Growth attribution (037)

- Where people came from is three server facts, all written through RPCs
  only: `set_signup_source` (the optional sign-up answer, `HeardFrom` raw
  values are 037's check list), `my_referral_code` and
  `redeem_referral_code` (one per account, refusals `MWG0x`). The code rules
  live once in `SignupAttribution.normalizedCode`, mirroring 037's SQL.
- Attribution never blocks sign-up: it is sent after the profile is saved
  (or from `PendingProfileDraft` after email confirmation), the answer
  silently, the invite code with a toast.


## Onboarding v3

- Back returns to the beat the guest came from (`OnboardingV3Machine`'s
  trail), shown as it was left going forward: the demo undoes only what later
  beats did (`OnboardingV3Demo.rewind`), and the camera and the song playing
  are derived from the beat and the demo (`OnboardingV3Flow.restore`), never
  left where a later beat put them.
- The welcome's city drum is timed only by `OnboardingV3Drum` (pure, plain
  seconds: hold, change, pause, land on the guest's city); the view sleeps
  until `nextChange` and keyframes one change per `changes` bump. The city
  list is the one array `OnboardingV3Drum.cities`. VoiceOver and accessibility
  sizes get the static line (`Style.still`), Reduce Motion a cross-fade.

## Talking to the server (0.3.1 fixes)

- Every PostgREST request goes through `PostgRESTBackend.send`, which uses
  `AuthorizedRequest`: signed in, a request never goes out anonymous, and a
  401 mints a new token (`MeadowAuth.invalidateToken`) and retries once.
  Token mints are single-flight in `BetterAuthClient`. Returning from the
  background re-validates the session (`AppModel.didBecomeActive`).
- RPCs that run `meadow_check_position` (nearby, reveal, nearest, areas,
  collect) spend `PositionBudget`, keyed by path, under the server's 30 a
  minute; a new one is a case in `PositionBudget.Use(path:)`. Past the
  budget the call throws the server's own MW429, so callers handle one
  refusal. Pace refusals (`PositionBudget.isPaceRefusal`) never toast for
  something the app asked by itself. Location fixes are handled one pass at
  a time (`FixCoalescer`).
- The profile row has one writer: the auth service at sign-up. The app only
  PATCHes it.

## Analytics

- A new event name is a case in `Analytics.Event` and a row in a numbered
  migration's `analytics_event_names` (018, 041), deployed before the build
  that sends it: the server refuses a whole batch with an unknown name.
- Onboarding steps go through `OnboardingFunnel` (both flows), the plant
  flow through `AppModel+Activation`. Props are enum strings, counts and
  flags only, as the privacy policy's "Usage data" describes.

## Celebrations (Meadow+ · 04 Bloom)

- A one-off celebration is a pure timeline (`PlusCelebration`: beats, skip
  rule, poses as functions of time, unit-tested) drawn by one view in a
  `TimelineView(.animation(paused:))` that pauses when it ends. Haptics fire
  from a `.task` at the beat times, never from the frame. Reduce Motion is a
  cross-fade to the final frame, no particles.
- It reuses Meadow's art (`RustleTuftArt`, `MarkerView`, the marker
  particles); `MEADOW_PLUS_AT` freezes a frame for screenshots.

## Meadow+ (042)

- The server is the entitlement: `my_plus()` (`AppModel.plus`). StoreKit is
  the fast local hint between paying and the server agreeing
  (`PlusEntitlement.isMember`). Every verified transaction's JWS goes to
  meadow-auth `POST /plus/sync` (purchase, restore, `Transaction.updates`)
  before it is finished; purchases carry `appAccountToken` = the account id.
- Names the app shares with the server live in `MeadowPlusContract`.
- Badges: others' come only from the server's `badge_kind` (null for free
  accounts and hidden badges; never `is_premium`). Your own come from
  `MyRankBadge` in the environment. Which badges a name shows is
  `NameBadgeRules`, nowhere else; free or hidden means no badge and no rank
  by your name, with the rank shown privately on your own profile.
- Selling waits for `BetaMode.paidLaunch`. Every paywall opens through
  `presentPaywall` / `presentMiniPaywall` / `plantLimitCard`, gated by
  `AppModel.sellsPlus` (paid launch, or Settings › Developer › Preview
  paywalls). Prices and trial words come from StoreKit through
  `PlusOfferCopy`, never typed.
- Pollen gold (`Meadow.Pollen`) marks membership only: green is the only
  action colour, and gold never fills a button.
