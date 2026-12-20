import Foundation
import CoreLocation
import Observation
import SwiftUI

/// The brain of Meadow: owns services, backend, settings and all shared state.
/// Injected once via `.environment(...)` in MeadowApp.
@MainActor
@Observable
final class AppModel {

    // MARK: - Services

    let location = LocationService()
    let player = PreviewPlayer()
    let toasts = ToastCenter()
    /// View counts on posts and replies, and reporting what was seen.
    let views = ViewCounts()
    /// The map markers' enter, leave, plant and collect beats.
    let markerBeats = MarkerBeats()
    /// The Apple Music playlist collected songs go to. See `AppModel+MyMeadow`.
    let myMeadow: MyMeadowPlaylist
    /// "Add to Apple Music queue". See `AppModel+MyMeadow`.
    let appleMusicQueue: AppleMusicQueue
    /// The timed auto-collect session, and its Live Activity.
    let collectSession: CollectSession
    /// Where profile photos go.
    ///
    /// Local while there is no server to hold them, remote otherwise — and the
    /// difference is not cosmetic. A device-local avatar is a `file://` path
    /// that means nothing on anybody else's phone, so every profile but your
    /// own rendered a placeholder and the uploads people made during signup
    /// were, from the outside, never made at all.
    private(set) var media: ProfileMediaStore = LocalProfileMediaStore()
    let distance = DistanceLog()
    let subscriptions = SubscriptionStore()
    /// Which features get used. Reports to Meadow's own server and nowhere
    /// else; see `Analytics` for the list of what it refuses to record.
    let analytics: Analytics
    let placeResolver: PlaceResolving = GeocoderPlaceResolver()
    /// The one container above the tab bar — now playing *and* seed detail.
    let seedPlayer = SeedPlayer()
    /// What the Music app is playing. Idle unless `settings.showsAppleMusic`.
    let systemMusic = SystemMusicNowPlaying()
    /// Plants what the Music app is playing. See `AppModel+AutoPlant`.
    let autoPlanter = AutoPlanter()
    /// Notification actions (auto-plant's Undo and Turn Off). Held here so it
    /// exists from launch, including a background launch for an action.
    let notificationResponder = NotificationResponder()
    /// This phone's APNs token, once APNs has said it. Kept to unregister it
    /// at sign-out. See `AppModel+Push`.
    @ObservationIgnored var pushToken: String?
    /// When this process last gave the server `pushToken`, so coming back to
    /// the foreground confirms the registration without repeating the upload.
    /// The Garden export is running; a second tap is ignored.
    @ObservationIgnored private var isExportingPlaylist = false
    @ObservationIgnored var pushTokenUploaded: (token: String, at: Date)?
    /// Where a tapped push leads, for the Feed to open in its stack.
    var pushDestination: NotificationDestination?
    /// Set by a screen that invites a post (the empty Feed); the root view
    /// opens the composer and clears it.
    var composeRequested = false
    /// A post to quote: opens the composer with it inside.
    var quoteRequested: Activity?

    /// Things that have happened to you. Owned here rather than by the inbox
    /// screen, because the unread badge outlives that screen — a count that
    /// only exists while the inbox is open is a count that is always zero
    /// where it matters.
    private(set) var notifications: NotificationInbox

    /// Writing, replying to, deleting and pinning your own posts. See there.
    private(set) var posts: PostActions

    /// Which tab is showing. On the model rather than in `MainTabView` so a
    /// screen can send you somewhere else — the map's avatar goes to Profile.
    var selectedTab: AppTab = .explore

    /// How much room the floating tab bar and the home indicator take at the
    /// bottom, measured rather than guessed.
    ///
    /// There is no API for the tab bar's height, and hardcoding it was wrong
    /// twice in both directions — 88 left a visible hole, 40 and 52 overlapped.
    /// Tab *content* is inset by the bar, so a zero-height probe inside a tab
    /// reads the real number and the player positions against it.
    var tabBarInset: CGFloat = 88

    private(set) var backend: MeadowBackend
    private(set) var catalog: MusicCatalog
    /// Nil while running on the mock — there's nobody to authenticate as.
    private(set) var auth: (any MeadowAuth)?

    // MARK: - Settings

    struct Settings: Codable {
        var hasOnboarded = false
        var provider: MusicProviderKind = .previewCatalog
        var mapLook: MapLook = .meadow
        /// The wash colour of the `custom` map look.
        var mapTint: MapTint = .sage
        /// Whether the plant button sits beside the tab bar or inside it.
        var navigationBarStyle: NavigationBarStyle = .separate
        /// Washes the now playing pill with the song's cover colours, still
        /// rather than moving (`PillTint`). On unless the person turned it off.
        var tintedPill: Bool {
            get { tintedPillChoice ?? true }
            set { tintedPillChoice = newValue }
        }
        /// What the person chose for `tintedPill`, nil until they touch the
        /// switch. Nil is left out of the saved settings entirely, which is how
        /// "never set" (on, and follows the default) differs from "set off".
        /// A new key: the first 1.2.4 test builds saved `tintedPill: false` for
        /// everyone as a plain default, which says nothing about a choice.
        var tintedPillChoice: Bool?
        var autoCollectEnabled = true
        var notificationsEnabled = false
        #if DEBUG
        /// Debug-only entitlement override, so premium paths can be exercised
        /// without a sandbox purchase. Not in release builds at all.
        var devPremiumOverride = false
        #endif
        /// Ordered genre preferences — first is highest priority. Used to sort
        /// search results and seed lists toward your taste.
        var genrePriorities: [String] = []
        #if DEBUG
        /// Talk to the self-hosted Meadow server rather than the local mock
        /// world. Named `usesSupabase` until it misled its own author — there
        /// has never been any Supabase in this app; the real backend is
        /// Postgres + PostGIS + PostgREST + Better Auth on sheepjet.
        /// Debug only: a release build has no other world to talk to.
        var usesMeadowServer = true
        #endif
        /// Send anonymous usage events to Meadow's own server. See
        /// `Analytics` for exactly what is and is not recorded, and Settings
        /// for how this is explained to the person choosing.
        var analyticsEnabled = true
        /// How the Music app's song reaches the player. Off until asked for:
        /// it needs Media Library permission, and reading someone's listening
        /// is not something to start doing by default. Turned on, it picks
        /// `AppleMusicInPlayer.defaultOn` unless the person chooses.
        var appleMusicInPlayer: AppleMusicInPlayer = .off
        /// Whether the Music app is read at all. The old switch, kept as a view
        /// of the mode so its callers did not each learn the new option.
        var showsAppleMusic: Bool {
            get { appleMusicInPlayer != .off }
            set {
                guard newValue != showsAppleMusic else { return }
                appleMusicInPlayer = newValue ? .defaultOn : .off
            }
        }
        /// Put each collected song in the "My Meadow" playlist as it is
        /// collected. Only consulted while the playlist is offered at all.
        var autoAddToMyMeadow = true
        /// When finds were last appended to My Meadow. Seeds collected
        /// after this are the pending ones; nil means everything is pending.
        var lastBufferExportAt: Date?
        /// The Explore map's tilt, heading and zoom, saved when the camera
        /// settles. Nil until the person first moves the map.
        var mapCamera: SavedMapCamera?
        /// Plant the Music app's song where you hear it. Off until asked for,
        /// and only acted on with `showsAppleMusic` on. See `AutoPlantRule`.
        var autoPlant = false
        /// Meadow+: auto-plant keeps going with Meadow closed, during an
        /// auto-collect walk. On by default, as the beta always did.
        var backgroundAutoPlant = true
        /// Where auto-plant never plants. Nil until set; Meadow has no other
        /// idea of where home is (`homePlace` is a feed room, not a spot).
        var autoPlantHome: AutoPlantRule.HomeZone?
        #if DEBUG
        /// The multi-area rustle experiment (`RustlePatches`). Development
        /// builds only, so the owner can compare it with the single patch
        /// from the map's tools menu; a release build has the single patch.
        var multiRustle = true
        #endif

        init() {}

        /// Tolerant decoding: Swift's synthesised initialiser throws on a
        /// missing key even when the property has a default, so adding or
        /// renaming a field would silently wipe everyone's settings back to
        /// defaults on upgrade. Every key is optional here instead.
        /// The pre-rename spelling of `usesMeadowServer`.
        /// `showsAppleMusic` is the switch `appleMusicInPlayer` replaced.
        #if DEBUG
        private enum LegacyKeys: String, CodingKey { case usesSupabase, showsAppleMusic }
        #else
        private enum LegacyKeys: String, CodingKey { case showsAppleMusic }
        #endif

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
                (try? container.decodeIfPresent(T.self, forKey: key)) .flatMap { $0 } ?? fallback
            }
            hasOnboarded         = value(.hasOnboarded, false)
            provider             = value(.provider, .previewCatalog)
            autoCollectEnabled   = value(.autoCollectEnabled, true)
            mapLook              = value(.mapLook, .meadow)
            mapTint              = value(.mapTint, .sage)
            navigationBarStyle   = value(.navigationBarStyle, .separate)
            tintedPillChoice     = value(.tintedPillChoice, nil)
            notificationsEnabled = value(.notificationsEnabled, false)
            #if DEBUG
            devPremiumOverride   = value(.devPremiumOverride, false)
            #endif
            genrePriorities      = value(.genrePriorities, [])
            analyticsEnabled     = value(.analyticsEnabled, true)
            let legacy = try? decoder.container(keyedBy: LegacyKeys.self)
            appleMusicInPlayer   = value(.appleMusicInPlayer, nil)
                ?? AppleMusicInPlayer(legacyShowsAppleMusic:
                    (legacy.flatMap { try? $0.decodeIfPresent(Bool.self, forKey: .showsAppleMusic) }) ?? false)
            autoAddToMyMeadow    = value(.autoAddToMyMeadow, true)
            lastBufferExportAt   = value(.lastBufferExportAt, nil)
            mapCamera            = value(.mapCamera, nil)
            autoPlant            = value(.autoPlant, false)
            backgroundAutoPlant  = value(.backgroundAutoPlant, true)
            autoPlantHome        = value(.autoPlantHome, nil)
            #if DEBUG
            multiRustle          = value(.multiRustle, true)
            // Reads the old key too, but defaults to the server either way:
            // an install that predates the rename should move onto real data,
            // not stay on the demo world because of an absent key.
            usesMeadowServer     = value(.usesMeadowServer, nil)
                ?? (legacy.flatMap { try? $0.decodeIfPresent(Bool.self, forKey: .usesSupabase) } ?? true)
            #endif
        }
    }

    var settings: Settings {
        didSet {
            persistSettings()
            analytics.isEnabled = settings.analyticsEnabled
            collectSession.autoCollectEnabled = settings.autoCollectEnabled
            if settings.showsAppleMusic != oldValue.showsAppleMusic
                || settings.autoPlant != oldValue.autoPlant { syncAppleMusic() }
            if settings.backgroundAutoPlant != oldValue.backgroundAutoPlant
                || settings.autoPlantHome != oldValue.autoPlantHome { syncBackgroundAutoPlant() }
            // Here rather than in `setProvider`, because onboarding and the
            // pending signup draft set the provider directly, and a new Apple
            // Music listener kept searching the preview catalog until relaunch.
            if settings.provider != oldValue.provider {
                catalog = MusicCatalogFactory.catalog(for: settings.provider, auth: auth)
            }
        }
    }

    /// Session-only genre filter for the Explore map (nil = show everything).
    var activeGenreFilter: String? {
        didSet {
            markerBeats.seedsChanged(from: mapSeeds(genre: oldValue), to: visibleSeeds)
        }
    }

    /// The rooms you are standing in, finest first. Empty until a fix and a
    /// gazetteer lookup have both landed, which is the state the feed labels
    /// "Everyone" rather than pretending to be local.
    private(set) var placeChain: [Place] = []

    /// The room the community feed opens on.
    ///
    /// Defaults to the *widest* resolved room rather than the finest, and
    /// deliberately: a neighbourhood with four posts a week is deader than a
    /// global firehose, and emptiness is the real risk with this feature. It
    /// narrows by hand from the feed's own control.
    var homePlace: Place? {
        didSet { persistHomePlace() }
    }

    /// Non-nil while the paywall is showing. Anything in the app can set this,
    /// and RootView presents it — so a blocked action never has to know how
    /// the paywall is wired up.
    var paywall: PaywallReason?
    /// The contextual mini paywalls (Figma 553:*), presented by RootView.
    var miniPaywall: MiniPaywall?
    /// The "Add the Meadow cover" card after My Meadow is first made,
    /// presented by RootView.
    var coverOffer: CoverOffer?
    /// The plant-limit card, shown before song picking.
    var plantLimitCard: PlantLimit?
    /// Your Meadow+ membership from the server (`my_plus()`); nil until it
    /// answers, or on a server without it.
    var plus: PlusMembership?
    /// The one-off celebration on screen (`PlusCelebrationView`).
    var plusCelebration: PlusCelebration.Variant?
    #if DEBUG
    /// Settings › Developer › Preview paywalls: lets the paywalls open
    /// before paid launch, for the owner. Debug builds only: a release
    /// build opens a paywall only when `BetaMode` sells (Guideline 2.5.19).
    var previewingPaywalls = false
    /// Developer: read your membership as free (or `MEADOW_PLUS_STATE`'s
    /// state), to see the free and paid screens on a founding account.
    var simulatedPlus: PlusMembership? = PlusMembership.simulated(ProcessInfo.processInfo.environment["MEADOW_PLUS_STATE"])
    #endif

    /// A seed opened from the feed, a profile or the inbox that has not been
    /// revealed to you: the server sent it without its song (040), so it opens
    /// as its mystery card rather than the player. RootView presents it.
    var mysterySeed: MysteryOpening?

    /// Opens a seed in the player. Every surface calls this rather than
    /// presenting its own sheet, which is what makes the container feel like
    /// one place rather than seven.
    func open(_ seed: Seed) {
        // A seed reached from the feed or a profile carries a rounded position
        // (seed_cards withholds a stranger's exact spot). If the map already
        // has it nearby, take the map's exact point, so reach and collecting
        // are judged from where the seed really is, and its reveal.
        var seed = seed
        let near = nearbySeeds.first(where: { $0.id == seed.id })
        if let near {
            seed.latitude = near.latitude
            seed.longitude = near.longitude
            seed.isRevealedToMe = seed.isRevealedToMe || near.isRevealedToMe
            // The map may have revealed it since this copy was fetched.
            if seed.isTrackWithheld && !near.isTrackWithheld {
                seed.track = near.track
                seed.message = near.message
            }
        }
        // No song to play: the mystery card, with directions only when the
        // spot is the map's exact one (seed_cards rounds a stranger's).
        guard !seed.isTrackWithheld else {
            mysterySeed = MysteryOpening(seed: seed, hasExactSpot: near != nil)
            return
        }
        seedPlayer.open(seed)
    }

    // MARK: - Apple Music now playing

    /// Whether the pill is showing the Music app rather than a Meadow preview.
    ///
    /// Two players, one pill, and whichever started last has it. A preview
    /// taking over pauses the Music app (see `wireAppleMusic`), and the Music
    /// app starting again stops the preview and takes the pill back.
    private(set) var appleMusicOwnsPill = false

    /// The Music app's song, while it has the pill.
    var appleMusicTrack: MusicTrack? { appleMusicOwnsPill ? systemMusic.track : nil }

    /// Something is making sound, or could at a tap, from either player. What
    /// closing an open seed falls back to: the pill, rather than nothing.
    var hasMusicForPill: Bool { player.nowPlaying != nil || appleMusicTrack != nil }

    /// Whether the play button for `track` does anything. A Music app song
    /// always can, because its button is a remote; anything else needs a preview.
    func canPlay(_ track: MusicTrack) -> Bool {
        track.previewURL != nil || appleMusicTrack?.id == track.id
    }

    /// Your nearest live planting of `track`, which is what turns the Music
    /// app's song into a seed the pill can open. See `Seed.nearestPlanting`.
    func nearestPlanting(of track: MusicTrack) -> Seed? {
        Seed.nearestPlanting(of: track.providerTrackID, in: plantedSeeds,
                             from: location.currentCoordinate)
    }

    /// The Settings toggle and the map's explainer card. Asks for permission on
    /// the way on, and reverts when it is refused, because a switch that reads
    /// "on" and shows nothing is worse than one that stays off and says why.
    func setShowsAppleMusic(_ enabled: Bool) async {
        guard enabled else { await setAppleMusicInPlayer(.off); return }
        await setAppleMusicInPlayer(settings.showsAppleMusic ? settings.appleMusicInPlayer : .defaultOn)
    }

    /// The Settings picker. Any option but Off asks for permission first.
    func setAppleMusicInPlayer(_ mode: AppleMusicInPlayer) async {
        guard mode != .off else { settings.appleMusicInPlayer = .off; return }
        let granted = await SystemMusicNowPlaying.requestAuthorization()
        analytics.log(.appleMusicResult, ["granted": .bool(granted)])
        guard granted else {
            settings.appleMusicInPlayer = .off
            toasts.error("Meadow can't see Apple Music. Allow Media & Apple Music for Meadow in iOS Settings.")
            return
        }
        settings.appleMusicInPlayer = mode
    }

    /// The option Settings shows as chosen: Off while iOS refuses access,
    /// whatever is saved, because a checked option that does nothing is worse
    /// than Off with a way to fix it.
    var appleMusicInPlayerShown: AppleMusicInPlayer {
        SystemMusicNowPlaying.isAuthorized ? settings.appleMusicInPlayer : .off
    }

    /// The pill was swiped away while it showed the Music app. The song keeps
    /// playing; the pill returns when the Music app starts playing again, and
    /// on the next song too with `followEverySong`.
    func releaseAppleMusicPill() { appleMusicOwnsPill = false }

    #if DEBUG
    /// Puts `track` in the pill as if the Music app were playing it, for
    /// previews, which have no system player and no permission to ask for.
    func mockAppleMusic(_ track: MusicTrack) {
        systemMusic.mock(track)
        appleMusicOwnsPill = true
        seedPlayer.showPill()
    }
    #endif

    /// Starts or stops watching the Music app to match the setting. Also run at
    /// launch, where permission revoked in iOS Settings meanwhile leaves it off.
    private func syncAppleMusic() {
        guard settings.showsAppleMusic, SystemMusicNowPlaying.isAuthorized else {
            systemMusic.stop()
            player.onWillPlay = nil
            appleMusicOwnsPill = false
            autoPlanter.stopTicking()
            syncBackgroundAutoPlant()
            return
        }
        wireAppleMusic()
        systemMusic.start()
        syncAutoPlantTimer()
    }

    private func wireAppleMusic() {
        systemMusic.onStartedPlaying = { [weak self] start in
            guard let self, settings.appleMusicInPlayer.showsPill(on: start) else { return }
            player.stop()
            appleMusicOwnsPill = true
            seedPlayer.showPill()
        }
        systemMusic.onCleared = { [weak self] in
            guard let self, appleMusicOwnsPill else { return }
            appleMusicOwnsPill = false
            if seedPlayer.seed == nil, player.nowPlaying == nil { seedPlayer.dismiss() }
        }
        systemMusic.onChanged = { [weak self] in
            Task { await self?.evaluateAutoPlant(.musicOrTimer) }
        }
        player.onWillPlay = { [weak self] in
            guard let self else { return }
            appleMusicOwnsPill = false
            systemMusic.pause()
        }
    }

    /// Opens a seed named only by id — what a notification row has to work
    /// with. Silent on failure by design: a seed referenced by a notification
    /// can have expired, and an error toast about something that simply is not
    /// there any more explains nothing a person can act on.
    func openSeed(_ id: UUID) {
        Task {
            guard let seed = try? await backend.seed(id) else {
                toasts.show("That seed is gone now.", symbol: "clock.badge.xmark")
                return
            }
            open(seed)
        }
    }

    /// The single entitlement check: the server's `my_plus()`, with StoreKit
    /// as the fast local hint while a purchase is on its way to the server
    /// (`PlusEntitlement`). Every beta account is a founding member there.
    var isPremium: Bool {
        #if DEBUG
        if settings.devPremiumOverride { return true }
        #endif
        return PlusEntitlement.isMember(server: plus, storeKitActive: subscriptions.isSubscribed,
                                        storeKitRefused: isStoreKitPlusRefused)
    }

    /// Whether a Meadow+ feature appears at all: always for a member, and for
    /// everybody after paid launch (free then meets the lock). Free accounts
    /// see no selling surface before launch.
    var showsPaidFeatures: Bool { isPremium || BetaMode.showsPaidFeatures }

    /// Whether the paywalls may open: after paid launch, or in a preview.
    var sellsPlus: Bool {
        #if DEBUG
        if previewingPaywalls { return true }
        #endif
        return BetaMode.sellsSubscription
    }

    func presentPaywall(_ reason: PaywallReason) {
        // The backstop. Paid surfaces are removed from the UI one by one, but
        // this is the only door onto the paywall, so closing it here means a
        // call site missed anywhere else still cannot put it on screen.
        guard sellsPlus else { return }
        paywall = reason
    }

    /// The same door for the contextual sheets.
    func presentMiniPaywall(_ kind: MiniPaywall) {
        guard sellsPlus else { return }
        miniPaywall = kind
    }

    /// Gate for a premium action: returns false and shows the paywall when the
    /// user isn't entitled.
    @discardableResult
    func requirePremium(_ reason: PaywallReason) -> Bool {
        guard isPremium else {
            presentPaywall(reason)
            return false
        }
        return true
    }

    // MARK: - State

    private(set) var me: UserProfile? {
        didSet {
            // Signed out: a wait for someone else's account ends here.
            if me == nil, oldValue != nil { pendingMemberCelebration = false }
            guard me != nil, pendingMemberCelebration else { return }
            pendingMemberCelebration = false
            celebrate(.member)
        }
    }
    /// A Meadow+ purchase whose celebration waits for the account id.
    var pendingMemberCelebration = false
    /// Counts server membership answers, so a purchase can tell whether the
    /// server answered while it ran (`purchasePlus`).
    var plusAnswers = 0
    /// The server's last refusal of a transaction, for the purchase alert.
    var lastPlusSyncRefusal: PlusSyncError?
    /// A purchase or restore is in flight: its alert speaks for sync
    /// refusals, not a toast.
    var isPurchasingPlus: Bool { quietPlusSyncs > 0 }
    /// How many purchases, restores and launch syncs are in flight. A count,
    /// not a flag: when a restore overlaps the quiet launch sync, the first
    /// to finish must not switch the toasts back on under the other.
    var quietPlusSyncs = 0
    /// The server's `other_account` refusal, kept per account so StoreKit's
    /// hint stops making that account a member (`PlusEntitlement`).
    var plusRefusal = PlusRefusalMemory.load() {
        didSet { if plusRefusal != oldValue { plusRefusal.save() } }
    }
    /// The server's last member-or-not answer per account, kept across
    /// launches (`PlusStoreKitHint`).
    var plusLastAnswer = PlusLastAnswerMemory.load() {
        didSet { if plusLastAnswer != oldValue { plusLastAnswer.save() } }
    }
    /// Every Meadow+ label (Settings row, Meadow+ screen) reads this, so
    /// they agree with `isPremium` whatever StoreKit loaded and when.
    var plusDisplay: PlusDisplay {
        PlusDisplay(server: plus, storeKitActive: subscriptions.isSubscribed,
                    storeKitPlan: subscriptions.activePlan?.rawValue, storeKitRefused: isStoreKitPlusRefused)
    }
    /// Whether StoreKit's hint must not count for whoever is signed in now
    /// (`PlusStoreKitHint`).
    var isStoreKitPlusRefused: Bool {
        let account = auth?.userID ?? me?.id
        return !PlusStoreKitHint.counts(server: plus, refused: plusRefusal.applies(to: account),
                                        purchasedThisSession: account != nil && plusBridgeAccount == account,
                                        lastKnownMember: plusLastAnswer.wasMember(account))
    }
    /// The account that bought Meadow+ in this session, whose StoreKit
    /// state bridges the wait for the server.
    var plusBridgeAccount: UUID?
    /// Accounts whose StoreKit transaction went to the server this launch.
    var plusSyncedAccounts: Set<UUID> = []
    #if DEBUG
    /// `adoptAccountForTesting`: the celebration ledger's key in tests.
    var testAccountID: UUID?
    #endif
    #if DEBUG
    /// Onboarding v3's seed that a plant could not send yet: shown on the
    /// map as waiting, with a tap to try again (`AppModel+HeldSeed`).
    var heldSeed: OnboardingV3HeldSeed?
    #endif
    /// Every change reaches `markerBeats`, which plays it on the map.
    private(set) var nearbySeeds: [Seed] = [] {
        didSet {
            markerBeats.seedsChanged(from: mapSeeds(nearby: oldValue), to: visibleSeeds)
        }
    }
    /// Mysteries fetched but drawn only as rustle from where you are now
    /// (`MysteryFunnel.hidden`). Written by `updateBands` alone.
    var hiddenMysteries: Set<UUID> = [] {
        didSet {
            guard hiddenMysteries != oldValue else { return }
            markerBeats.seedsChanged(from: mapSeeds(hidden: oldValue), to: visibleSeeds)
        }
    }
    /// Seeds a reveal is being asked for, so overlapping fixes ask once.
    @ObservationIgnored var revealsAsked: Set<UUID> = []
    /// Also on the map, wherever they are (`OwnSeedsOnMap`), so a change
    /// plays there too.
    private(set) var plantedSeeds: [Seed] = [] {
        didSet {
            markerBeats.seedsChanged(from: mapSeeds(planted: oldValue), to: visibleSeeds)
        }
    }
    private(set) var collectedSeeds: [Seed] = []
    /// This week's plantings and this account's limit, from the server.
    private(set) var allowance = PlantingAllowance.standard
    /// The server's last answer, kept apart from the `.standard` fallback so
    /// the app can tell "not limited yet" from "not loaded".
    private(set) var serverAllowance: PlantingAllowance?
    /// The free limits are not on yet: copy says when they start.
    var freeLimitsPending: Bool {
        PlantingAllowance.freeLimitsPending(server: serverAllowance, isMember: isPremium)
    }
    var plantsThisWeek: Int { allowance.used }
    /// What the empty map says about the closest seed further away.
    private(set) var nearestSeed: NearestSeedHint = .unknown
    /// When the app asked `nearest_seed`, within the last hour.
    private var nearestAsks: [Date] = []
    /// Set by a collect: the next ask skips the 30 s wait.
    private var nearestAfterCollect = false
    /// `seed_areas` (034): nil until it answers, and whenever it is missing
    /// or fails, which leaves the rustle on the nearest area alone.
    private(set) var seedAreas: [SeedArea]?
    private var seedAreasAsked: (at: Date, from: CLLocationCoordinate2D)?
    /// The quest board, claims and celebrations. See there.
    private(set) var quests: QuestCenter
    /// Nameplates: the catalog and what you own (docs/nameplates/CONTRACT.md).
    private(set) var nameplates: NameplateStore
    private(set) var activity: [DailyActivity] = []

    private var lastFetchCoordinate: CLLocationCoordinate2D?
    /// Fetches started, so only the newest answer lands. See `NearbyRefetch`.
    private var nearbyFetchCount = 0
    private var nearbyFailures = 0
    private var nearbyRetry: Task<Void, Never>?
    /// When the map's seeds last came back, for `refreshNearbyIfStale`.
    @ObservationIgnored private var nearbyFetchedAt: Date?
    /// A freshness refresh is in flight; another waits for it.
    @ObservationIgnored private var nearbyRefreshing = false
    @ObservationIgnored private var fixes = FixCoalescer<CLLocationCoordinate2D>()
    /// The plant sheet open now, for the funnel. See `AppModel+Activation`.
    @ObservationIgnored var plantFlow: PlantFlowVisit?
    private var bootstrapped = false
    private var communityTimer: Timer?

    // MARK: - Init

    #if DEBUG
    /// Running inside an XCTest host.
    static var isUnderTest: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
    #endif

    init() {
        var loadedSettings: Settings
        if let data = UserDefaults.standard.data(forKey: "meadow.settings"),
           let loaded = try? JSONDecoder().decode(Settings.self, from: data) {
            loadedSettings = loaded
        } else {
            loadedSettings = Settings()
        }
        #if DEBUG
        // Testers walk signup here; on the server its last step creates a real account.
        if Autopilot.scene == .onboarding || Autopilot.scene == .onboardingV3 {
            loadedSettings.hasOnboarded = false
            loadedSettings.usesMeadowServer = false
        }
        // Under XCTest (the test host and every AppModel a test builds) the
        // app stays on the demo world: no test may reach the real server.
        if Self.isUnderTest { loadedSettings.usesMeadowServer = false }
        // `MEADOW_NAVBAR=inBar|separate`: either bar, on the demo world, for
        // screenshots of the tab bar.
        if let bar = ProcessInfo.processInfo.environment["MEADOW_NAVBAR"].flatMap(NavigationBarStyle.init) {
            loadedSettings.navigationBarStyle = bar
            loadedSettings.hasOnboarded = true
            loadedSettings.usesMeadowServer = false
        }
        // `MEADOW_DEMO=1`: the demo world, onboarded, for screenshots that
        // must never touch a real account.
        if ProcessInfo.processInfo.environment["MEADOW_DEMO"] == "1" {
            loadedSettings.hasOnboarded = true
            loadedSettings.usesMeadowServer = false
        }
        #endif
        settings = loadedSettings

        // Release always talks to the real server. The demo world stays
        // reachable in debug builds — it is genuinely useful for working on the
        // app offline or against a server mid-migration — but a shipped build
        // quietly serving invented seeds and invented walking history would be
        // worse than one that fails loudly.
        #if DEBUG
        var wantsServer = FeatureFlags.backendSwitch ? loadedSettings.usesMeadowServer : true
        if Self.isUnderTest { wantsServer = false }
        #else
        let wantsServer = true
        #endif

        let resolvedBackend: MeadowBackend
        // Held in a local as well as on `self`: the analytics sink below is
        // built before every stored property is assigned, and until then Swift
        // will not let the initialiser read `self.auth`.
        var resolvedAuth: BetterAuthClient?
        if wantsServer,
           let client = try? BetterAuthClient(),
           let remote = try? PostgRESTBackend(auth: client) {
            auth = client
            resolvedAuth = client
            resolvedBackend = remote
            // Captured as a closure rather than the client itself: the store
            // is Sendable and the client is main-actor bound.
            media = RemoteProfileMediaStore(
                upload: { [weak client] data, kind in
                    guard let client else { throw AuthError.notSignedIn }
                    return try await client.uploadMedia(data, kind: kind, mimeType: "image/jpeg")
                },
                uploadVideo: { [weak client] fileURL, progress in
                    guard let client else { throw AuthError.notSignedIn }
                    return try await client.uploadMediaFile(at: fileURL, kind: .post,
                                                            mimeType: "video/mp4", progress: progress)
                })
        } else {
            // Only a development build may land on the demo world. A shipped
            // build reaching here has no server configured (APIConfig is a
            // compile-time constant), and should stop rather than serve
            // invented seeds as if they were real.
            #if DEBUG
            resolvedBackend = MockBackend()
            #else
            fatalError("Meadow has no server configured. Fill in APIConfig.")
            #endif
        }
        backend = resolvedBackend

        // The sink follows the backend: a mock world has no server to report
        // to, and inventing analytics for invented seeds would poison the one
        // dataset that is supposed to describe real behaviour.
        let sink: any AnalyticsSink
        if let client = resolvedAuth,
           APIConfig.isConfigured, let apiURL = URL(string: APIConfig.apiURL) {
            sink = PostgRESTAnalyticsSink(baseURL: apiURL,
                                          token: { [weak client] in try? await client?.postgrestToken() })
        } else {
            #if DEBUG
            sink = ConsoleAnalyticsSink()
            #else
            sink = NullAnalyticsSink()
            #endif
        }
        analytics = Analytics(sink: sink)
        analytics.isEnabled = loadedSettings.analyticsEnabled

        notifications = NotificationInbox(backend: resolvedBackend)
        posts = PostActions(backend: resolvedBackend, toasts: toasts)
        quests = QuestCenter(backend: resolvedBackend)
        nameplates = NameplateStore(backend: resolvedBackend)
        // The demo world has no Apple Music account behind it, so it keeps
        // its playlist in memory rather than writing to a real library.
        #if DEBUG
        myMeadow = MyMeadowPlaylist(library: resolvedBackend is MockBackend
                                    ? DemoMusicLibrary() as any MusicLibraryWriting
                                    : AppleMusicLibrary())
        appleMusicQueue = AppleMusicQueue(player: resolvedBackend is MockBackend
                                          ? DemoMusicQueue() as any MusicQueueing
                                          : SystemMusicQueue())
        #else
        myMeadow = MyMeadowPlaylist(library: AppleMusicLibrary())
        appleMusicQueue = AppleMusicQueue(player: SystemMusicQueue())
        #endif
        catalog = MusicCatalogFactory.catalog(for: loadedSettings.provider, auth: resolvedAuth)

        location.distanceLog = distance
        collectSession = CollectSession(location: location, toasts: toasts,
                                        autoCollectEnabled: loadedSettings.autoCollectEnabled)
        // Charts need history to be worth looking at; only the mock world is
        // allowed to invent it — and the moment we are on a real server, any
        // invented history it left behind is thrown away rather than shown.
        #if DEBUG
        if backend is MockBackend {
            distance.seedDemoHistoryIfEmpty()
        } else {
            distance.discardDemoHistory()
        }
        #else
        distance.discardDemoHistory()
        #endif
        if let data = UserDefaults.standard.data(forKey: "meadow.homePlace"),
           let stored = try? JSONDecoder().decode(Place.self, from: data) {
            homePlace = stored
        }
        #if DEBUG
        startCommunitySimulation()
        #endif
        Task { await myMeadow.refreshAccess() }
        Task { await appleMusicQueue.refreshAccess() }
        observeReactions()
        wireAutoPlantNotifications()
        markerBeats.origin = { [weak self] in self?.location.currentCoordinate }
        markerBeats.viewer = { [weak self] in self?.backend.currentUserID }
    }

    /// Likes landing from the feed or a profile lane, folded back into the seed
    /// lists the map and garden read from. A planted seed's activity id is the
    /// seed's own id, so the two sides of the app are talking about the same row.
    private func observeReactions() {
        Task { [weak self] in
            for await note in NotificationCenter.default.notifications(named: .meadowDidReact) {
                guard let self, let change = ActivityReactionChange.from(note),
                      let liked = change.liked else { continue }
                applyToSeed(change.activityID) { seed in
                    guard seed.isLikedByMe != liked else { return }
                    seed.isLikedByMe = liked
                    seed.likeCount = max(0, seed.likeCount + (liked ? 1 : -1))
                }
            }
        }
        Task { [weak self] in
            for await note in NotificationCenter.default.notifications(named: .meadowReactionFailed) {
                guard let self else { return }
                toasts.error(note.object as? String ?? "That didn't go through. Try again.")
            }
        }
    }

    private func persistHomePlace() {
        guard let homePlace, let data = try? JSONEncoder().encode(homePlace) else {
            UserDefaults.standard.removeObject(forKey: "meadow.homePlace")
            return
        }
        UserDefaults.standard.set(data, forKey: "meadow.homePlace")
    }

    /// Resolves the room chain for a coordinate and adopts one as home if
    /// nothing has been chosen yet. Cheap to call on every fix — the resolver
    /// caches to about 110 m, so walking a street is one lookup.
    func refreshPlaces(around coordinate: CLLocationCoordinate2D) async {
        let chain = await placeResolver.places(at: coordinate)
        guard !chain.isEmpty else { return }
        placeChain = chain
        let kept = Self.homePlace(keeping: homePlace, in: chain)
        if kept != homePlace { homePlace = kept }
    }

    /// The room to keep once the chain resolves. A remembered room you are
    /// still in stays. One you are no longer in (you moved city, or walked
    /// into another neighbourhood) gives way to the room of the same size
    /// here, so "my neighbourhood" stays a neighbourhood, and failing that to
    /// the widest room, the same default a first launch gets.
    static func homePlace(keeping saved: Place?, in chain: [Place]) -> Place? {
        guard !chain.isEmpty else { return saved }
        if let saved, chain.contains(saved) { return saved }
        if let saved, let sameSize = chain.first(where: { $0.level == saved.level }) { return sameSize }
        return chain.last
    }

    private func persistSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: "meadow.settings")
        }
    }

    // MARK: - Lifecycle

    /// Kick everything off once the UI appears.
    func start() async {
        // Location handling belongs here, not on a screen. Anything that reacts
        // to movement now does so whichever tab the app opened on.
        location.onFix = { [weak self] coordinate in
            guard let self else { return }
            Task { await self.handleLocationChange(coordinate) }
        }
        // Membership, "Always" and the settings are all read fresh as Meadow
        // leaves the screen, which is when background auto-plant matters.
        location.onLeavingForeground = { [weak self] in self?.syncBackgroundAutoPlant() }

        syncAppleMusic()
        #if DEBUG
        simulateAutoPlantIfAsked()
        showDebugToastsIfAsked()
        if let screen = Self.debugScreen { selectedTab = screen == "garden" ? .garden : .profile }
        openDebugPaywallIfAsked()
        #endif

        location.onPrompt = { [weak self] level, granted in
            guard let self else { return }
            if let granted {
                analytics.log(.locationResult, ["level": .string(level), "granted": .bool(granted)])
            } else {
                analytics.log(.locationPromptShown, ["level": .string(level)])
            }
        }

        // A stored session has to be revalidated before anything reads data.
        await auth?.restore()
        // After the restore, so the launch's own events carry the account
        // (they arrived with no user id before, and could not be joined).
        analytics.userID = auth?.userID
        analytics.startSession()
        analytics.log(.appOpened)
        analytics.start()
        // A session that survived a reinstall (the Keychain outlives
        // UserDefaults) arrives with `hasOnboarded` false. Ask the account,
        // not the device, before choosing a screen.
        if auth?.isSignedIn == true && !settings.hasOnboarded {
            // Bounded: LaunchView waits on this, and a dead network must not
            // hold it there. Out of time, the gate decides as it does when
            // the fetch fails, and the full reload below tries again.
            await reloadProfile(within: .seconds(8))
            _ = gateSignedInAccount()
        }
        // Only now does the app know which of the two screens is right. On a
        // fresh install `restore()` returns immediately, so this costs a
        // single frame rather than a visible wait.
        isRestoringSession = false

        // StoreKit only starts once Meadow+ is on sale: before that a build
        // fetches no products and holds no transaction listener.
        if BetaMode.sellsSubscription { startStore() }

        // Don't ask for location over the sign-in screen: a permission prompt
        // with no context behind it is the one most people decline. It's
        // requested once they're past auth and looking at the map.
        if !needsAuthentication && settings.hasOnboarded {
            location.requestPermission()
            location.startTracking()
        }
        await reloadProfile()
        await refreshPushRegistration()
        await refreshPlus()
        await loadGarden()
        await refreshWeeklyCounters()
        refreshQuests()
        // Nameplate art and ownership: the bundled scenes draw until this lands.
        Task { await nameplates.load() }
        Task { await nudgeIfOutdated() }

        // The demo world is planted around the *first GPS fix* (see
        // handleLocationChange). If no fix arrives — permission denied,
        // simulator with no location — fall back to the Toronto anchor.
        Task {
            try? await Task.sleep(for: .seconds(6))
            if !bootstrapped {
                bootstrapped = true
                await backend.bootstrap(around: nil, places: placeChain)
                await refreshNearby(force: true)
            }
        }
    }

    /// The app came back to the foreground. A token that lapsed while it was
    /// away is replaced before the first request rather than by its 401, and
    /// a session the server has ended signs the person out here, once,
    /// instead of failing every screen with an error.
    func didBecomeActive() async {
        guard let auth, auth.isSignedIn else { return }
        await auth.restore()
        if !auth.isSignedIn { forgetAccount(); return }
        // A renewal, lapse or refund may have reached the server meanwhile,
        // and StoreKit's local hint may have lapsed while the app slept.
        if subscriptions.isStarted { await subscriptions.refreshEntitlement() }
        await refreshPlusAfterRenewalChange()
        // Launch was the only time the token was confirmed, and an upload that
        // failed then stayed failed until the next cold start, which for an
        // app left in the switcher can be weeks. Only when notifications are
        // on: off means there is nothing to confirm or remove here.
        if settings.notificationsEnabled { await refreshPushRegistration() }
        // Your seeds from another device or auto-plant, for the map's own
        // seeds layer (`OwnSeedsOnMap`) as much as the garden.
        await loadGarden(maxAge: 120)
    }

    /// Called whenever the user's position changes (GPS or simulator). One
    /// pass at a time, from the newest fix (`FixCoalescer`).
    func handleLocationChange(_ coordinate: CLLocationCoordinate2D) async {
        guard fixes.arrive(coordinate) else { return }
        var fix: CLLocationCoordinate2D? = coordinate
        while let next = fix {
            await handleFix(next)
            fix = fixes.finished()
        }
    }

    private func handleFix(_ coordinate: CLLocationCoordinate2D) async {
        // First, so a session past its end time never collects one more seed.
        collectSession.checkExpiry()
        if !bootstrapped {
            bootstrapped = true
            // Before the world is scattered, so the demo seeds land in the room
            // the person is actually standing in rather than in no room at all.
            await refreshPlaces(around: coordinate)
            await backend.bootstrap(around: coordinate, places: placeChain)
            await refreshNearby(force: true)
            // Scattering the demo world takes a few seconds of catalog lookups,
            // which is long enough for a feed to have already loaded and found
            // nothing. Tell it the world arrived.
            NotificationCenter.default.post(name: .meadowFeedDidChange, object: nil)
            return
        }

        await refreshPlaces(around: coordinate)

        if let last = lastFetchCoordinate {
            let moved = CLLocation(latitude: last.latitude, longitude: last.longitude)
                .distance(from: CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude))
            if moved >= GameRules.refetchDistance {
                await refreshNearby(force: true)
            }
        } else {
            await refreshNearby(force: true)
        }
        updateBands(at: coordinate)
        // Before collecting: a seed is revealed before it can be picked up,
        // so the garden never receives a mystery.
        await revealNearby(at: coordinate)

        // Only from a precise fix: an indoor or reduced-accuracy one could
        // hand over seeds the person never walked to.
        if settings.autoCollectEnabled, let precise = location.actionableCoordinate {
            await autoCollectNearby(around: precise)
        }
        await evaluateAutoPlant(.locationFix)
    }

    // MARK: - Seeds

    /// Takes a person's seeds off the map the moment they are blocked or
    /// muted. The server already filters them, but the map holds what it
    /// fetched before that, so without this they stayed until a relaunch.
    /// A seed open in the player goes with them.
    func hideSeeds(plantedBy userID: UUID) {
        nearbySeeds.removeAll { $0.planterID == userID }
        if seedPlayer.seed?.planterID == userID { seedPlayer.dismiss() }
    }

    /// One reported seed, gone from the map at once, like `hideSeeds`.
    func hideSeed(_ seedID: UUID) {
        nearbySeeds.removeAll { $0.id == seedID }
        if seedPlayer.seed?.id == seedID { seedPlayer.dismiss() }
    }

    /// Fetches the map's seeds again if they are older than `maxAge`, so a
    /// seed someone else planted nearby appears without a restart. Driven
    /// by Explore while it is on screen and the app is active. Quiet: a
    /// failure here is retried like any other but shows no toast, since the
    /// person did nothing.
    func refreshNearbyIfStale(olderThan maxAge: TimeInterval) async {
        guard !nearbyRefreshing,
              NearbyRefetch.isStale(fetchedAt: nearbyFetchedAt, now: .now, maxAge: maxAge) else { return }
        nearbyRefreshing = true
        defer { nearbyRefreshing = false }
        await refreshNearby(force: true, quiet: true)
    }

    func refreshNearby(force: Bool = false, quiet: Bool = false) async {
        guard let coordinate = location.currentCoordinate else { return }
        if !force, lastFetchCoordinate != nil { return }
        nearbyFetchCount += 1
        let fetch = nearbyFetchCount
        do {
            let seeds = try await remembered(backend.nearbySeeds(around: coordinate, radius: GameRules.discoveryRadius))
            // A slower fetch from where you were must not overwrite this one.
            guard NearbyRefetch.isCurrent(fetch: fetch, latestStarted: nearbyFetchCount) else { return }
            nearbySeeds = seeds
            updateBands(at: coordinate)
            lastFetchCoordinate = coordinate
            nearbyFetchedAt = .now
            nearbyFailures = 0
            nearbyRetry?.cancel()
            nearbyRetry = nil
        } catch BackendError.signedOut {
            // Nobody to fetch for: no toast, and nothing to retry until sign-in.
            return
        } catch {
            guard NearbyRefetch.isCurrent(fetch: fetch, latestStarted: nearbyFetchCount) else { return }
            // Seeds from the last place that answered are not near you now.
            if let here = location.currentCoordinate {
                nearbySeeds = NearbyRefetch.keptAfterFailure(nearbySeeds, at: here)
            }
            // Pace refusals (MW429, MW430) are the app asking too fast, not
            // something the person can act on: retried quietly.
            if !quiet, nearbyFailures == 0, !PositionBudget.isPaceRefusal(error) {
                toasts.error(error.localizedDescription)
            }
            nearbyFailures += 1
            scheduleNearbyRetry()
            return
        }
        await refreshNearestSeed(around: coordinate)
        #if DEBUG
        await refreshSeedAreas(around: coordinate)
        #endif
    }

    /// Whether Settings › Developer asked to replay onboarding v3.
    private static var onboardingReplayPending: Bool {
        #if DEBUG
        OnboardingV3Flag.isReplayPending
        #else
        false
        #endif
    }

    #if DEBUG
    /// Turns the multi-area rustle on or off, asking for its areas at once.
    func setMultiRustle(_ on: Bool) {
        settings.multiRustle = on
        seedAreas = nil
        seedAreasAsked = nil
        guard on, let here = location.currentCoordinate else { return }
        Task { await refreshSeedAreas(around: here) }
    }

    /// The multi-area rustle's areas, on the nearby fetch's cadence and
    /// inside `seed_areas`' own limit (`RustlePatches.shouldAsk`). Decoration
    /// nobody asked for, so never a toast: a server without 034 falls back
    /// to the nearest area, and a refusal (MW429 slow down, MW430 location
    /// jump) or a network error keeps the last good areas.
    private func refreshSeedAreas(around coordinate: CLLocationCoordinate2D) async {
        guard settings.multiRustle else { return }
        guard RustlePatches.shouldAsk(last: seedAreasAsked, here: coordinate) else { return }
        seedAreasAsked = (.now, coordinate)
        do {
            seedAreas = try await backend.seedAreas(around: coordinate, radius: RustlePatches.fetchRadius)
        } catch MeadowBackendError.unsupported {
            seedAreas = nil
        } catch {
            // Kept as they are.
        }
    }
    #endif

    /// A still phone sends no more fixes, so a refused fetch (the server's
    /// location-jump check) would otherwise never be tried again.
    private func scheduleNearbyRetry() {
        nearbyRetry?.cancel()
        guard let delay = NearbyRefetch.retryDelay(afterFailures: nearbyFailures) else {
            nearbyRetry = nil
            return
        }
        nearbyRetry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            await self.refreshNearby(force: true)
        }
    }

    /// The compass's server answer (021, 035). Asked only when nothing on
    /// the map is left to collect (`SeedCompass.needsHint`), at most every
    /// 30 s except right after a collect, and within `NearestSeedPolicy`'s
    /// hourly budget, under the server's 120 an hour.
    private func refreshNearestSeed(around coordinate: CLLocationCoordinate2D) async {
        guard SeedCompass.needsHint(nearbySeeds, viewer: backend.currentUserID) else { return }
        let now = Date.now
        nearestAsks = NearestSeedPolicy.pruned(nearestAsks, now: now)
        guard NearestSeedPolicy.shouldAsk(asked: nearestAsks, afterCollect: nearestAfterCollect, now: now) else { return }
        nearestAsks.append(now)
        nearestAfterCollect = false
        let result: Result<NearestSeed?, Error>
        do { result = .success(try await backend.nearestSeed(to: coordinate)) } catch { result = .failure(error) }
        // A refusal (MW429, a location jump) or a failure keeps the last
        // answer on screen, without a toast: a hint nobody asked for.
        nearestSeed = nearestSeed.updated(with: result)
    }

    /// How much of `seed` the map may show you.
    func visibility(of seed: Seed) -> SeedVisibility {
        seed.visibility(viewer: backend.currentUserID)
    }

    /// Seeds to draw on the map: inside the mystery band or revealed, plus
    /// your own live seeds anywhere (`OwnSeedsOnMap`), honoring the genre
    /// filter. Drawing only: proximity logic reads `nearbySeeds`.
    var visibleSeeds: [Seed] { mapSeeds() }

    /// `visibleSeeds` with any input swapped for an older value, so the
    /// marker beats compare like with like.
    private func mapSeeds(nearby: [Seed]? = nil, planted: [Seed]? = nil,
                          genre: String?? = nil, hidden: Set<UUID>? = nil) -> [Seed] {
        let nearby = nearby ?? nearbySeeds
        let genre = genre ?? activeGenreFilter
        let far = OwnSeedsOnMap.far(own: planted ?? plantedSeeds, nearby: nearby, viewer: backend.currentUserID,
                                    now: .now, skin: me?.markerSkin, shape: me?.markerShape)
        return Self.visible(nearby, genre: genre, hidden: hidden ?? hiddenMysteries)
            + Self.visible(far, genre: genre, hidden: [])
    }

    private static func visible(_ seeds: [Seed], genre: String?, hidden: Set<UUID>) -> [Seed] {
        seeds.filter { !hidden.contains($0.id) && (genre == nil || $0.track.genre == genre) }
    }

    /// Writes revealed copies over their mysteries in one change, so they
    /// turn over as one wave (`MarkerLifecycle.revealWave`).
    func applyReveals(_ revealed: [Seed]) {
        let byID = Dictionary(revealed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard nearbySeeds.contains(where: { byID[$0.id] != nil }) else { return }
        nearbySeeds = nearbySeeds.map { byID[$0.id] ?? $0 }
    }

    /// Genres present around the player right now (for the filter menu),
    /// ordered by the user's priorities first.
    var nearbyGenres: [String] {
        let genres = Set(nearbySeeds.compactMap { $0.track.genre })
        return genres.sorted { a, b in
            let pa = settings.genrePriorities.firstIndex(of: a) ?? .max
            let pb = settings.genrePriorities.firstIndex(of: b) ?? .max
            return pa == pb ? a < b : pa < pb
        }
    }

    /// Seeds left to plant now (this week's and today's allowance, whichever
    /// is lower), or `nil` for a member or while limits are off.
    var remainingDropsThisWeek: Int? {
        isPremium ? nil : allowance.remaining
    }

    /// The result of a plant. A failure carries its reason for the planting
    /// sheet to show itself: a toast would land underneath the sheet, so
    /// tapping Plant would look like nothing happened.
    enum PlantOutcome: Equatable {
        case planted
        case failed(String)
    }

    /// `announce: false` skips the planted toast, for a caller with its own
    /// (auto-plant's, which carries Undo).
    func plantSeed(track: MusicTrack, message: String?, announce: Bool = true, auto: Bool = false) async -> PlantOutcome {
        guard let coordinate = location.actionableCoordinate else {
            if location.currentCoordinate != nil && !location.isPrecise {
                return .failed("Turn on Precise Location for Meadow in Settings to plant right where you are.")
            }
            return .failed("Waiting for an accurate location fix. Try again in a moment.")
        }
        return await plantSeed(track: track, message: message, at: coordinate, announce: announce, auto: auto)
    }

    /// Plants at a chosen spot rather than the current fix: onboarding v3's
    /// held seed, planted where the guest stood (or moved the pin to) once
    /// the account exists.
    func plantSeed(track: MusicTrack, message: String?, at coordinate: CLLocationCoordinate2D,
                   announce: Bool = true, auto: Bool = false) async -> PlantOutcome {
        if let remaining = remainingDropsThisWeek, remaining <= 0 {
            analytics.log(.plantBlockedNoDrops)
            return .failed(PlantingAllowance.outOfSeedsMessage)
        }
        let wasFirst = isFirstPlant
        do {
            let lifetime = isPremium ? GameRules.premiumSeedLifetime : GameRules.freeSeedLifetime
            let spot = WriteLocation(latitude: coordinate.latitude,
                                     longitude: coordinate.longitude,
                                     places: placeChain)
            let seed = auto
                ? try await backend.autoPlantSeed(track: track, at: spot, lifetime: lifetime)
                : try await backend.plantSeed(track: track, message: message, at: spot, lifetime: lifetime)
            // Your own plant lands with a haptic; auto-plant's (`announce` off) quietly.
            markerBeats.expectPlant(seed.id, haptic: announce)
            nearbySeeds.append(seed)
            plantedSeeds.insert(seed, at: 0)
            allowance.used += 1
            logPlanted(wasFirst: wasFirst, announce: announce)
            if announce { toasts.show("Planted “\(track.title)” right here 🌱", symbol: "leaf.circle.fill") }
            refreshQuests()
            return .planted
        } catch BackendError.constraint(let code, let message)
                    where code == MeadowPlusContract.weeklyLimitCode || code == MeadowPlusContract.dailyLimitCode {
            // The server counted differently (another device, auto-plant):
            // take its numbers, so the next tap shows the limit card first.
            await refreshWeeklyCounters()
            return .failed(message)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    #if DEBUG
    /// The lifecycle autopilot's way to stage map data changes.
    func debugEditNearby(_ edit: (inout [Seed]) -> Void) { edit(&nearbySeeds) }
    #endif

    /// Takes an undone seed off the map and the garden, and gives its
    /// planting back. Only after the server removed it.
    func forgetPlantedSeed(_ id: UUID) {
        nearbySeeds.removeAll { $0.id == id }
        plantedSeeds.removeAll { $0.id == id }
        allowance.used = max(0, allowance.used - 1)
    }

    /// Why `seed` can or cannot be collected from where the phone thinks it is.
    /// One question, one answer — see `SeedReach`.
    func reach(to seed: Seed) -> SeedReach {
        // The precise fix, not the rough one: a fix kilometres wide (Precise
        // Location off, or indoors) must not auto-collect seeds nobody walked to.
        seed.reach(from: location.actionableCoordinate, viewer: backend.currentUserID)
    }

    /// Manual collect from the seed detail sheet or the player.
    ///
    /// Every refusal is decided here rather than round-tripping to the backend
    /// to be told no. The server now refuses the same cases itself
    /// (`collect_seed`, 005_seed_distance.sql); asking first is about saying
    /// why without a round trip, not about being the only guard.
    ///
    /// Each `SeedReach` maps to its own `CollectResult`. They stay distinct all
    /// the way out: a caller that cannot tell "we have no fix" from "you are
    /// 400 m away" from "the network failed" is the caller this whole type
    /// exists to stop us writing.
    func collect(_ seed: Seed) async -> CollectResult {
        let outcome = await collecting(seed)
        // A successful collect is already a row in `collections`; what that
        // table cannot show is the attempts that failed and why.
        analytics.log(.collectAttempt, ["outcome": .string(String(describing: outcome))])
        return outcome
    }

    private func collecting(_ seed: Seed) async -> CollectResult {
        switch reach(to: seed) {
        case .collectable:
            return await performCollect(seed)
        case .tooFar(let metres):
            // The measurement is already in hand — saying how far beats
            // repeating the radius at somebody who can see they are not there.
            toasts.show("\(metres.walkLabel) away. Get within \(Int(GameRules.collectRadius))m to collect.",
                        symbol: "figure.walk")
            return .tooFar
        case .locationUnknown:
            toasts.show("Finding you first, hang on.", symbol: "location.slash")
            return .locationUnknown
        case .expired:
            toasts.show("That seed has expired.", symbol: "clock.badge.xmark")
            return .expired
        case .ownSeed:
            return .ownSeed
        case .alreadyCollected:
            return .alreadyCollected
        }
    }

    /// `announce: false` leaves the toast to the caller, for a pass that
    /// collects several at once and says so in one line.
    private func performCollect(_ seed: Seed, auto: Bool = false, announce: Bool = true) async -> CollectResult {
        do {
            guard let coordinate = location.actionableCoordinate else { return .locationUnknown }
            let result = try await backend.collect(seedID: seed.id, at: coordinate)
            if result == .collected {
                analytics.log(.seedCollected, ["auto": .bool(auto)])
                markCollected(seed.id)
                await refreshNearestSeed(around: coordinate)
                collectSession.recordCollect(seedID: seed.id, title: seed.track.title,
                                             artist: seed.track.artistName, artworkURL: seed.track.artworkURL)
                if announce { toasts.show(CollectReceipt.single(title: seed.track.title), symbol: "checkmark.seal.fill") }
                autoAddToMyMeadow(seed.track)
                await loadGarden()
                refreshQuests()
            }
            return result
        } catch {
            // `.failed`, not `.tooFar`: the write broke, which says nothing
            // about where the person is standing.
            markerBeats.collectFailed(seed.id)
            // Auto-collect asks again on the next fix; a pace refusal there
            // is not news to anyone.
            if !(auto && PositionBudget.isPaceRefusal(error)) { toasts.error(error.localizedDescription) }
            return .failed
        }
    }

    private func markCollected(_ seedID: UUID) {
        if let index = nearbySeeds.firstIndex(where: { $0.id == seedID }) {
            nearbySeeds[index].isCollectedByMe = true
            nearbySeeds[index].pickUpCount += 1
            nearbySeeds[index].collectedAt = .now
        }
        // The last answer may be this very seed: keep it only when it is
        // provably another, and ask again now rather than on the timer.
        let collectedAt = nearbySeeds.first { $0.id == seedID }?.coordinate
        nearestSeed = nearestSeed.afterCollecting(at: collectedAt)
        nearestAfterCollect = true
        // The open player holds its own copy. An auto-collect while it is up
        // otherwise leaves a Collect button that can no longer do anything.
        if seedPlayer.seed?.id == seedID, seedPlayer.seed?.isCollectedByMe == false {
            seedPlayer.update {
                $0.isCollectedByMe = true
                $0.pickUpCount += 1
                $0.collectedAt = .now
            }
        }
    }

    private func autoCollectNearby(around coordinate: CLLocationCoordinate2D) async {
        let viewer = backend.currentUserID
        // A mystery waits for its reveal (the next fix): collecting it would
        // put a seed with no song in the garden and the toast.
        let candidates = nearbySeeds.filter {
            $0.visibility(viewer: viewer) == .revealed && $0.reach(from: coordinate, viewer: viewer).isCollectable
        }
        // The first pass for an account picks up everything already in reach,
        // which in a busy area was a toast per seed. That pass, and any other
        // that lands several at once, says it in one line.
        let firstPass = autoCollectViewer != viewer
        autoCollectViewer = viewer
        var titles: [String] = []
        for seed in candidates {
            if await performCollect(seed, auto: true, announce: false) == .collected { titles.append(seed.track.title) }
        }
        if let text = CollectReceipt.toastText(titles: titles, firstPass: firstPass) {
            toasts.show(text, symbol: "checkmark.seal.fill")
        }
    }

    /// Whose first auto-collect pass has happened, so a sign-in (or a fresh
    /// install) starts with a summary instead of a run of toasts.
    private var autoCollectViewer: UUID?

    // MARK: - Garden

    /// When the garden last loaded, so a tab that appears again can skip a
    /// fetch it made seconds ago.
    private var gardenLoadedAt: Date?

    /// `maxAge` skips the fetch when the garden is fresher than that. Pull to
    /// refresh passes nothing and always fetches.
    func loadGarden(maxAge: TimeInterval? = nil) async {
        if let maxAge, let gardenLoadedAt, Date.now.timeIntervalSince(gardenLoadedAt) < maxAge { return }
        do {
            let (planted, collected) = try await backend.gardenSeeds()
            plantedSeeds = planted
            collectedSeeds = collected
            gardenLoadedAt = .now
        } catch is CancellationError {
            // Pulling to refresh supersedes the request already in flight.
            // That is the feature working, not an error worth a toast.
        } catch let error as URLError where error.code == .cancelled {
        } catch BackendError.signedOut {
        } catch {
            toasts.error(error.localizedDescription)
        }
    }

    // MARK: - Social

    func toggleLike(_ seed: Seed) async {
        let newValue = !seed.isLikedByMe
        do {
            try await backend.setLiked(newValue, seedID: seed.id)
            applyToSeed(seed.id) {
                $0.isLikedByMe = newValue
                $0.likeCount += newValue ? 1 : -1
            }
            // A seed's activity id is the seed's id, so the feed and the
            // profile lanes can pick this up without refetching.
            ActivityReactionChange(activityID: seed.id, liked: newValue).post()
            refreshQuests()
        } catch {
            toasts.error(error.localizedDescription)
        }
    }

    private func applyToSeed(_ id: UUID, _ transform: (inout Seed) -> Void) {
        if let index = nearbySeeds.firstIndex(where: { $0.id == id }) {
            transform(&nearbySeeds[index])
        }
        if let index = plantedSeeds.firstIndex(where: { $0.id == id }) {
            transform(&plantedSeeds[index])
        }
        if let index = collectedSeeds.firstIndex(where: { $0.id == id }) {
            transform(&collectedSeeds[index])
        }
    }

    /// True when the write went through, so a screen only shows the new
    /// state once it is real.
    @discardableResult
    func setFollowing(_ following: Bool, userID: UUID) async -> Bool {
        do {
            try await backend.setFollowing(following, userID: userID)
            return true
        } catch {
            toasts.error(error.localizedDescription)
            return false
        }
    }

    /// True until the stored session has been checked.
    ///
    /// There are three launch states, not two, and collapsing them is what
    /// made the welcome screen flash before the map. `isSignedIn` needs a
    /// `userID`, and that only arrives once the Keychain token has been
    /// exchanged with the server — so the first frame of every launch says
    /// "signed out" even for somebody who is signed in, and the app renders
    /// the sign-up flow for as long as that round trip takes.
    private(set) var isRestoringSession = true

    /// True when the app is pointed at the server but nobody is signed in.
    /// The mock backend has no accounts, so it never gates.
    var needsAuthentication: Bool {
        guard let auth else { return false }
        return !auth.isSignedIn
    }

    /// Asks for location if it has never been asked, and tracks if allowed.
    /// Granting later starts tracking from the location delegate.
    func requestLocationIfNeeded() {
        switch location.authorizationStatus {
        case .notDetermined:
            location.requestPermission()
        case .authorizedWhenInUse, .authorizedAlways:
            location.startTracking()
        default:
            break
        }
    }

    /// Pulls down everything belonging to the account that just signed in.
    func didSignIn() async {
        analytics.userID = auth?.userID
        // First-run permission choices belong to signup, including "not now".
        // Returning users still receive the existing map-time request.
        if settings.hasOnboarded { location.requestPermission() }
        if location.authorizationStatus == .authorizedWhenInUse
            || location.authorizationStatus == .authorizedAlways {
            location.startTracking()
        }
        await reloadProfile()
        await applyPendingDraft()
        #if DEBUG
        // A guest's seed from onboarding v3, held through email confirmation.
        await plantHeldSeed()
        #endif
        await loadGarden()
        await refreshWeeklyCounters()
        await refreshNearby(force: true)
        refreshQuests()
        await refreshPushRegistration()
    }

    /// Finishes a signup that was interrupted by email confirmation.
    ///
    /// Runs after `reloadProfile`, so it writes onto the profile the server
    /// actually made rather than a guess at it, and only for the account the
    /// draft belongs to — signing in as somebody else must not paint a
    /// stranger's handle and photo onto this profile.
    private func applyPendingDraft() async {
        guard let draft = PendingProfileDraft.load(), var profile = me else { return }
        guard draft.handle.isEmpty == false else { PendingProfileDraft.clear(); return }

        profile.handle = draft.handle
        profile.displayName = draft.displayName
        profile.favoriteTrack = draft.favoriteTrack
        settings.provider = draft.provider

        // Uploaded now rather than at signup, because /media needs the session
        // that confirming the email is what produced.
        // A failed upload keeps whatever the profile had and says so, rather
        // than saving nil over it and losing the photo without a word.
        var photoFailed = false
        if let file = draft.avatarFile, let url = PendingProfileDraft.url(for: file),
           let data = try? Data(contentsOf: url) {
            do { profile.avatarURL = try await media.store(data, kind: .avatar, for: profile.id) }
            catch { photoFailed = true }
        }
        if let file = draft.bannerFile, let url = PendingProfileDraft.url(for: file),
           let data = try? Data(contentsOf: url) {
            do { profile.bannerURL = try await media.store(data, kind: .banner, for: profile.id) }
            catch { photoFailed = true }
        }
        if photoFailed {
            toasts.error("Your photo didn't upload. Add it again in Edit Profile.")
        }

        do {
            try await backend.updateProfile(profile)
            me = profile
            PendingProfileDraft.clear()
            if let attribution = draft.attribution { await applySignupAttribution(attribution) }
        } catch {
            // Kept for the next launch. A handle collision is the likely cause
            // and it is recoverable in Edit Profile, so this must not become a
            // draft that retries forever against a name somebody else owns.
            // On the code, not the text: the message is already the friendly
            // rewrite by now and no longer says "duplicate".
            if case BackendError.constraint(code: "23505", _) = error {
                toasts.error("That handle was taken while you confirmed your email. Pick another in Edit Profile.")
                PendingProfileDraft.clear()
            }
        }
    }

    func signOut() async {
        // First: removing the token needs the session that is about to end.
        await unregisterPushToken()
        await auth?.signOut()
        forgetAccount()
    }

    func deleteAccount(appleAuthorizationCode: String? = nil) async throws {
        guard let auth else { throw AuthError.notConfigured }
        try await auth.deleteAccount(appleAuthorizationCode: appleAuthorizationCode)
        forgetAccount()
    }

    /// Everything that belongs to the account rather than the device, cleared
    /// so the next person to sign in on this phone starts from nothing.
    func forgetAccount() {
        // The next account on this phone must be given the token again.
        pushTokenUploaded = nil
        // The day's auto-plant summary names this account's songs.
        AutoPlantNotifications.reset()
        views.reset()
        // Before anything else logs: an event credited to an account that is
        // no longer signed in is refused by the server.
        analytics.userID = nil
        plusRefusal.forget()
        plusBridgeAccount = nil
        // Meadow+ belongs to the account: the next one to sign in must not
        // inherit its membership, badge, sends or a waiting celebration.
        plus = nil
        plusSyncedAccounts = []
        lastPlusSyncRefusal = nil
        pendingMemberCelebration = false
        plusCelebration = nil
        collectSession.end(.stopped)
        seedPlayer.dismiss()
        me = nil
        nearbySeeds = []
        plantedSeeds = []
        collectedSeeds = []
        gardenLoadedAt = nil
        // Otherwise the first fix after signing back in, near where the last
        // person was, never refetches and the map stays empty.
        lastFetchCoordinate = nil
        player.stop()
        myMeadow.forget()
        settings.lastBufferExportAt = nil
        allowance = .standard
        nearestSeed = .unknown
        nearestAsks = []
        nearestAfterCollect = false
        seedAreas = nil
        seedAreasAsked = nil
        quests.clear()
        homePlace = nil
        UserDefaults.standard.removeObject(forKey: ActivityFeed.showsEveryoneKey)
        distance.clear()
        notifications.clear()
        pushDestination = nil
        // Onboarding belongs to an account, not the device. Left set, the next
        // sign-in skips straight past the funnel — so a brand-new Apple
        // account landed on a blank profile with no name or handle.
        settings.hasOnboarded = false
        // The tab outlives the account too. Signing out or deleting happens
        // from Profile, and this model is the same object when the next
        // account finishes signup, so that account opened on Profile.
        selectedTab = .explore
    }

    /// The one way out of onboarding, whichever door it was left by: the end
    /// of the funnel, logging in, or Apple recognising a returning planter.
    /// Always the map first. That is where Meadow starts, and a profile with
    /// nothing planted yet is the emptiest screen in the app to arrive on.
    func finishOnboarding() {
        selectedTab = .explore
        settings.hasOnboarded = true
        #if DEBUG
        // A replay that never reached the flow must not resurface later.
        OnboardingV3Flag.clearReplay()
        #endif
    }

    /// After a restore or a sign-in (with `me` already reloaded): a returning
    /// account goes straight into the app, whatever this device remembers.
    @discardableResult
    func gateSignedInAccount() -> OnboardingGate.Decision {
        let decision = OnboardingGate.decide(
            isSignedIn: auth?.isSignedIn == true, profile: me,
            hasOnboarded: settings.hasOnboarded,
            replayRequested: Self.onboardingReplayPending)
        if decision == .app && !settings.hasOnboarded { finishOnboarding() }
        return decision
    }

    // MARK: - Profile

    /// Your membership, and the badge your own profile row carries with it.
    func applyPlus(_ membership: PlusMembership) {
        plus = membership
        plusAnswers += 1
        plusRefusal.serverAnswered(membership)
        plusLastAnswer.serverAnswered(membership, account: auth?.userID ?? me?.id)
        me?.plusBadge = membership.badge()
    }

    func reloadProfile() async {
        // Only overwrite on success. This used to be `me = try?`, which meant a
        // failed *or cancelled* fetch set `me` to nil — and `MyProfileView`
        // renders a bare `ProgressView` whenever `me` is nil. So pulling to
        // refresh cancelled the in-flight request, blanked the profile, and
        // left a spinner that only a tab switch could clear.
        if let profile = try? await backend.currentProfile() { me = profile }
    }

    /// `reloadProfile`, given up after `limit`. Cancelling the fetch leaves
    /// `me` as it was.
    func reloadProfile(within limit: Duration) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.reloadProfile() }
            group.addTask { try? await Task.sleep(for: limit) }
            await group.next()
            group.cancelAll()
        }
    }

    /// Signup can't hide a failed save in a toast behind the onboarding screen.
    /// Keep the existing editing API, but let the first-run coordinator recover.
    func saveOnboardingProfile(_ profile: UserProfile) async throws {
        try await backend.updateProfile(profile)
        me = profile
    }

    func updateProfile(_ profile: UserProfile) async {
        do {
            try await backend.updateProfile(profile)
            me = profile
            toasts.show("Profile updated", symbol: "person.crop.circle.badge.checkmark")
        } catch {
            toasts.error(error.localizedDescription)
        }
    }

    // MARK: - Marker skins

    /// The marker skins the server says you own, from `refreshOwnedMarkerSkins`.
    private(set) var serverOwnedMarkerSkins: Set<MarkerSkin> = []

    /// The marker skins you own. The Meadow+ ones ("Part of Meadow+") belong
    /// to membership: a member (Founding or paid) owns them whether or not
    /// the server lists them yet, and nobody else does even if it still does.
    var ownedMarkerSkins: Set<MarkerSkin> {
        MarkerSkinCatalog.owned(serverOwnedMarkerSkins, isMember: isPremium)
    }

    func refreshOwnedMarkerSkins() async throws {
        serverOwnedMarkerSkins = try await backend.ownedMarkerSkins()
    }

    /// Equips a skin and shape. Optimistic: your profile and your seeds on the
    /// map change at once, and roll back with a toast if the server refuses.
    func equipMarkerSkin(_ skin: MarkerSkin, shape: MarkerShape) async {
        guard let previous = me else { return }
        guard ownedMarkerSkins.contains(skin) || skin == previous.markerSkin else {
            presentMiniPaywall(.seasonSkin(skin))
            return
        }
        apply(skin: skin, shape: shape)
        do {
            try await backend.equipMarkerSkin(skin, shape: shape)
        } catch {
            apply(skin: previous.markerSkin, shape: previous.markerShape)
            toasts.error(error.localizedDescription)
        }
    }

    /// The optimistic half of `equipNameplate` (AppModel+Nameplates).
    func applyNameplate(_ nameplateID: String?) {
        me?.nameplateID = nameplateID
    }

    private func apply(skin: MarkerSkin, shape: MarkerShape) {
        me?.markerSkin = skin
        me?.markerShape = shape
        let myID = me?.id
        for index in nearbySeeds.indices where nearbySeeds[index].planterID == myID {
            nearbySeeds[index].planterMarkerSkin = skin
            nearbySeeds[index].planterMarkerShape = shape
        }
    }

    // MARK: - Music provider

    func setProvider(_ kind: MusicProviderKind) {
        guard kind.isAvailable else {
            toasts.show("\(kind.displayName) support is on the roadmap, and payloads are already compatible.", symbol: "hourglass")
            return
        }
        settings.provider = kind
        Task { await myMeadow.refreshAccess() }
        Task { await appleMusicQueue.refreshAccess() }
        toasts.show("Music provider: \(kind.displayName)", symbol: kind.symbolName)
    }

    /// Export collected seeds to today's "Meadow Seeds <date>" playlist: made
    /// on the first tap, topped up with only the new songs after that.
    func exportCollectedToPlaylist() async {
        // The Garden's toolbar button was handing out a Meadow+ feature that
        // the Import sheet gates properly. Anyone who noticed would conclude
        // the paywall was theatre.
        guard requirePremium(.playlistImport) else { return }
        // Held here, not in the view, so a recreated view cannot start a second.
        guard !isExportingPlaylist else { return }
        let tracks = collectedSeeds.map(\.track)
        guard !tracks.isEmpty else {
            toasts.show("Collect some seeds first 🌱", symbol: "basket")
            return
        }
        isExportingPlaylist = true
        defer { isExportingPlaylist = false }
        let name = "Meadow Seeds \(Date.now.formatted(.dateTime.month(.abbreviated).day()))"
        do {
            let done = try await AppleMusicPlaylistExporter.exportToNamedPlaylist(tracks: tracks, name: name)
            let songs = done.added == 1 ? "1 new song" : "\(done.added) new songs"
            switch done.result {
            case .created:
                toasts.show("Added \(done.added) songs to “\(done.playlistName)” in Apple Music", symbol: "music.note.list")
            case .updated:
                toasts.show("Added \(songs) to “\(done.playlistName)”", symbol: "music.note.list")
            case .alreadyUpToDate:
                toasts.show("“\(done.playlistName)” is already up to date", symbol: "checkmark.circle")
            }
        } catch {
            toasts.error(error.localizedDescription)
        }
    }

    // MARK: - Quests

    private func refreshWeeklyCounters() async {
        let answer = try? await backend.plantingAllowance()
        if let answer { serverAllowance = answer }
        allowance = answer ?? .standard
    }

    /// Reloads the quest board. Counting happens on the server; the app only
    /// reports today's walk, which it measures and the server cannot.
    func refreshQuests() {
        #if DEBUG
        if let frame = Autopilot.questsFrame {
            quests.showFixture(QuestFixtures.board(frame), load: frame == .offline ? .failed : .loaded,
                               keep: QuestFixtures.keptClaims, celebration: QuestFixtures.celebration(frame),
                               celebratedQuest: QuestFixtures.celebratedQuest(frame))
            if frame == .scrolled { quests.scrollTarget = "genres-3" }
            return
        }
        #endif
        Task {
            let walkedToday = Int(distance.total(in: DateInterval(start: QuestFactory.dayStart(), end: .now)))
            let before = quests.toast?.id
            await quests.refresh(walkedToday: walkedToday, fallback: localQuestActivity)
            if let toast = quests.toast, toast.id != before, settings.notificationsEnabled {
                NotificationService.notify(title: toast.title, body: toast.subtitle)
            }
        }
    }

    /// What an older server without 028 gets: the counts this app has always
    /// kept. Likes arrive as a weekly number, so they are dated Monday:
    /// right for the weekly board, which is all that board shows.
    private func localQuestActivity() async -> QuestActivity {
        let likes = (try? await backend.likesGivenThisWeek()) ?? 0
        let weekStart = QuestFactory.currentWeekStart
        return QuestActivity(
            collected: collectedSeeds.compactMap { seed in seed.collectedAt.map { .init(at: $0, genre: seed.track.genre) } },
            planted: plantedSeeds.map { .init(at: $0.createdAt, placeIDs: $0.placeIDs) },
            likes: Array(repeating: weekStart, count: likes),
            walkedByDay: [weekStart: Int(distance.total(in: DateInterval(start: weekStart, end: .now)))])
    }

    // MARK: - Stats

    struct StatsSummary {
        var planted = 0
        var collected = 0
        var pickupsReceived = 0
        var likesReceived = 0
        var uniqueArtists = 0
        var uniqueGenres = 0
        var distanceKm = 0.0
        var topSeed: Seed?
    }

    var statsSummary: StatsSummary {
        var summary = StatsSummary()
        summary.planted = plantedSeeds.count
        summary.collected = collectedSeeds.count
        summary.pickupsReceived = plantedSeeds.reduce(0) { $0 + $1.pickUpCount }
        summary.likesReceived = plantedSeeds.reduce(0) { $0 + $1.likeCount }
        summary.uniqueArtists = Set(collectedSeeds.map { $0.track.artistName }).count
        summary.uniqueGenres = Set(collectedSeeds.compactMap { $0.track.genre }).count
        summary.distanceKm = distance.totalMeters / 1000
        summary.topSeed = plantedSeeds.max { $0.pickUpCount < $1.pickUpCount }
        return summary
    }

    func loadActivity() async {
        activity = (try? await backend.activity(days: 7)) ?? []
    }

    /// Whether this run is on the local demo world (`MockBackend`), which
    /// only development builds contain.
    var isOnDemoWorld: Bool {
        #if DEBUG
        backend is MockBackend
        #else
        false
        #endif
    }

    // MARK: - Community simulation (mock mode)

    #if DEBUG

    private func startCommunitySimulation() {
        guard backend is MockBackend else { return }
        communityTimer = Timer.scheduledTimer(withTimeInterval: 40, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let mock = self.backend as? MockBackend else { return }
                if let event = mock.simulateCommunityActivity() {
                    if event.notifies {
                        self.toasts.show(event.message, symbol: "bell.fill", tint: .pink)
                        if self.settings.notificationsEnabled {
                            NotificationService.notify(title: event.title, body: event.message)
                        }
                    }
                    await self.loadGarden()
                }
            }
        }
    }

    // MARK: - Developer tools

    func rescatterDemoSeeds() async {
        guard let mock = backend as? MockBackend, let coordinate = location.currentCoordinate else { return }
        await mock.rescatter(around: coordinate, places: placeChain)
        await refreshNearby(force: true)
        toasts.show("Demo seeds re-planted around you", symbol: "sparkles")
    }

    func resetAllData() async {
        (backend as? MockBackend)?.resetAllData()
        settings = Settings()
        nearbySeeds = []
        plantedSeeds = []
        collectedSeeds = []
        me = nil
        bootstrapped = false
        lastFetchCoordinate = nil
        quests.clear()
        await start()
    }
    #endif
}
