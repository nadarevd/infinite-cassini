import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let isOnboarding = model.needsAuthentication || !model.settings.hasOnboarded

        return Group {
            if Self.showsMarkerGallery {
                markerGallery
            } else if Self.showsPlusCelebration {
                plusCelebration
            } else if model.isRestoringSession {
                // Neither screen is correct yet. Showing one and swapping it
                // is worse than showing neither for a frame.
                LaunchView()
            } else if isOnboarding {
                // One flow covers both cases: a first run and a signed-out
                // return land in the same place, at different stages.
                #if DEBUG
                if OnboardingV3Flag.isOn { OnboardingV3Flow() } else { OnboardingFlow() }
                #else
                OnboardingFlow()
                #endif
            } else {
                MainTabView()
            }
        }
        // Crossfade, not a slide. The launch screen is not a place somebody
        // navigated to, so it should not appear to be left behind.
        .animation(.easeInOut(duration: 0.2), value: model.isRestoringSession)
        .overlay(alignment: .top) {
            // Onboarding is a closed conversation: quest completions and
            // community chatter interrupting a sign-up form is noise from an
            // account that doesn't exist yet.
            if !isOnboarding && !model.isRestoringSession { ToastOverlay() }
        }
        // One presentation point for the whole app: any blocked action just
        // sets `model.paywall` and this picks it up.
        .fullScreenCover(item: $model.paywall) { reason in
            // `presentPaywall` refuses to set this before paid launch, except
            // in a developer preview. Full screen: the sky runs under the
            // status bar (Paywall v2, 581:4092).
            PaywallView(reason: reason)
        }
        .sheet(item: $model.miniPaywall) { kind in
            MiniPaywallSheet(kind: kind)
        }
        .sheet(item: $model.coverOffer) { offer in
            CoverOfferCard(title: offer.title) {
                model.coverOffer = nil
                Task { await model.saveMyMeadowCover(title: offer.title) }
            } dismiss: {
                model.coverOffer = nil
            }
            .presentationDetents([.height(190)])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $model.plusCelebration) { variant in
            PlusCelebrationView(variant: variant, profile: model.me) { model.plusCelebration = nil }
        }
        // A seed opened from the feed, a profile or the inbox that is still a
        // mystery to you (the map presents its own).
        .sheet(item: $model.mysterySeed) { opening in
            MysterySeedCard(seed: opening.seed, hasExactSpot: opening.hasExactSpot)
                .presentationDetents([.height(220)])
                .presentationDragIndicator(.visible)
        }
        .task {
            // The gallery is a static page; it needs no session or location.
            guard !Self.showsMarkerGallery, !Self.showsPlusCelebration else { return }
            await model.start()
        }
        // One source for your own tier wherever your name appears.
        .environment(\.myRankBadge, model.me.map { me in
            MyRankBadge(userID: me.id, tier: model.quests.shownBadge ?? me.questBadge,
                        plus: model.plus?.badge(), knowsMembership: model.plus != nil)
        })
    }
}

extension RootView {
    #if DEBUG
    static let showsMarkerGallery = Autopilot.scene == .markers || Autopilot.scene == .nameplates
    static let showsPlusCelebration = Autopilot.scene == .plusCelebration
    #else
    static let showsPlusCelebration = false
    static let showsMarkerGallery = false
    #endif

    @ViewBuilder fileprivate var markerGallery: some View {
        #if DEBUG
        if Autopilot.scene == .nameplates { NameplateGallery() } else { MarkerGallery() }
        #endif
    }

    @ViewBuilder fileprivate var plusCelebration: some View {
        #if DEBUG
        PlusCelebrationView(variant: Autopilot.plusVariant, profile: Autopilot.plusProfile,
                            frozenAt: Autopilot.plusFrozenAt)
        #endif
    }
}

enum AppTab: Hashable {
    case explore, garden, feed, profile
    /// Not a destination — selecting it opens the plant or compose sheet.
    /// The detached button of the separate style.
    case plant
    /// The same create button as an item inside the bar. A tag of its own:
    /// SwiftUI matches tabs across updates by value, and with one shared tag
    /// switching styles kept the old item (its role and place) and only
    /// swapped its label, until a relaunch rebuilt the bar.
    case plantInBar

    var isCreate: Bool { self == .plant || self == .plantInBar }

    /// Whether the create button on this tab writes a post rather than plants
    /// a seed. The Meadow and your own profile are both places you *say*
    /// something; the map and the garden are places you *leave* something.
    var writes: Bool {
        switch self {
        case .feed, .profile:  return true
        case .explore, .garden, .plant, .plantInBar: return false
        }
    }
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    private var selection: AppTab { model.selectedTab }

    private var barStyle: NavigationBarStyle { model.settings.navigationBarStyle }

    /// The style the bar last settled in. While it trails `barStyle` the bar
    /// is drawn with no create item at all: the iOS 26 tab bar keeps its
    /// detached `.search` item when SwiftUI swaps it for an ordinary one in a
    /// single update (only the label changed, until a relaunch rebuilt the
    /// bar), so the old item is removed in one update and the new one added
    /// in the next.
    @State private var settledStyle: NavigationBarStyle?

    private var shownStyle: NavigationBarStyle? {
        settledStyle == nil || settledStyle == barStyle ? barStyle : nil
    }

    private var createTitle: String { selection.writes ? "New post" : "Plant a seed" }

    private var showsAccessory: Bool { model.seedPlayer.detent != .hidden && model.hasMusicForPill }

    @State private var showPlant = false
    @State private var showCompose = false
    /// The post the open composer is quoting, if it was opened by Quote.
    @State private var composeQuote: Activity?

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Explore", image: "map", value: AppTab.explore) {
                ExploreMapView()
                    .background(TabBarInsetProbe())
            }
            Tab("Garden", image: "leaf", value: AppTab.garden) {
                GardenView()
            }
            // The in-bar style: the same create button, as an ordinary bar
            // item between Garden and Feed, so VoiceOver and the large content
            // viewer read it in place. The four destinations keep their
            // positions in this builder either way, so switching styles never
            // rebuilds a tab's content (the map keeps its camera).
            if shownStyle == .inBar {
                Tab(value: AppTab.plantInBar) {
                    Color.clear
                } label: {
                    Label {
                        Text(createTitle)
                    } icon: {
                        Image(uiImage: PlantBarIcon.image(writes: selection.writes))
                    }
                }
                .accessibilityLabel(createTitle)
            }
            Tab("Feed", image: "account-tie-voice", value: AppTab.feed) {
                FeedView()
            }
            Tab("Profile", image: "bxs-user-circle", value: AppTab.profile) {
                MyProfileView()
            }

            // The detached button belongs to whichever tab has something to
            // create, and every tab does: a seed from the map or the garden, a
            // post from the feed or your own profile. `.search` is the only
            // role iOS 26 renders detached from the bar, and the selection
            // interception below turns it into the right action.
            if shownStyle == .separate {
                Tab(value: AppTab.plant, role: .search) {
                    Color.clear
                } label: {
                    Label(createTitle,
                          systemImage: selection.writes ? "square.and.pencil" : "plus")
                }
            }
        }
        .animation(.smooth(duration: 0.35), value: shownStyle)
        .task(id: barStyle) {
            guard settledStyle != barStyle else { return }
            if settledStyle != nil {
                // Let the bar commit the removal before adding the new item.
                try? await Task.sleep(for: .milliseconds(60))
                guard !Task.isCancelled else { return }
            }
            settledStyle = barStyle
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // The in-bar button takes its touches before the bar does, so the
        // selection capsule never starts toward it (see PlantBarShield).
        .background {
            if shownStyle == .inBar {
                PlantBarShield(title: createTitle,
                               image: PlantBarIcon.image(writes: selection.writes)) {
                    tabSelection.wrappedValue = .plantInBar
                }
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        // Any screen can start planting (the garden's empty state does) and
        // gets the same allowance check as the create button.
        .environment(\.startPlanting, StartPlantingAction { startPlanting() })
        // The pill is the system's accessory, so it sits where iOS puts Now
        // Playing: above the bar, or inline once the bar minimizes. Disabled
        // rather than emptied: an empty accessory still leaves its glass.
        .tabViewBottomAccessory(isEnabled: showsAccessory) {
            NowPlayingAccessory()
        }
        // A disabled accessory reports nothing, and a card opened without
        // music must not grow out of where the pill used to be.
        .onChange(of: showsAccessory) { _, shows in
            if !shows { model.seedPlayer.accessory = nil }
        }
        // The card and the page are an overlay we own: the accessory has one
        // fixed height and cannot be dragged open. The card grows out of the
        // accessory's frame, so the two read as one object.
        .overlay(alignment: .bottom) {
            // Spans the whole screen: the card rests over the accessory, or
            // 8pt above the bar when there is none, and the page is the screen.
            // Not the keyboard's: with it, the page ends at the keyboard and
            // its composer stays above it.
            SeedPlayerView()
                .ignoresSafeArea(.container)
        }
        .onChange(of: model.player.nowPlaying?.id) { _, id in
            // Only ever *opens* the pill. Never closes on nil: `play()` calls
            // `stop()` first, so `nowPlaying` is briefly nil on every track
            // change — and dismissing there wiped the open seed and collapsed
            // the player the instant you pressed play.
            if id != nil { model.seedPlayer.showPill() }
        }
        // Any tab change, however it happened (a tap, meadow://garden), shrinks
        // an open player back to the pill. The detent's own animation runs it.
        .onChange(of: model.selectedTab) { model.seedPlayer.collapseToPill() }
        .sheet(isPresented: $showPlant, onDismiss: { model.plantFlowClosed() }) {
            SongSearchSheet()
        }
        .onChange(of: showPlant) { _, open in if open { model.plantFlowOpened(surface: "map") } }
        .sheet(item: Binding(get: { model.plantLimitCard }, set: { model.plantLimitCard = $0 })) { limit in
            PlantLimitSheet(limit: limit)
        }
        // Every way in (a relaunch, email, Apple, a finished signup) ends
        // here, so this is where the map gets its location. Asking only from
        // `start()` missed a reinstall or sign-out followed by signing in.
        .task { model.requestLocationIfNeeded() }
        // meadow://garden, from the auto-collect Live Activity's
        // "Open Garden" button.
        .onOpenURL { url in
            guard url.scheme == "meadow" else { return }
            if url.host() == "garden" { model.selectedTab = .garden }
        }
        #if DEBUG
        .task { await runAutopilot() }
        #endif
        .onChange(of: model.composeRequested) { _, requested in
            guard requested else { return }
            model.composeRequested = false
            composeQuote = nil
            showCompose = true
        }
        .onChange(of: model.quoteRequested) { _, post in
            guard let post else { return }
            model.quoteRequested = nil
            composeQuote = post
            showCompose = true
        }
        .sheet(isPresented: $showCompose) {
            // A quote starts clean; otherwise a post that failed to send comes
            // back, with what it was quoting.
            ComposePostView(initial: composeQuote == nil ? model.posts.failedDraft : nil,
                            quoting: composeQuote ?? model.posts.failedDraft?.quoting) { draft in
                guard let author = model.me?.actor else { throw AuthError.notSignedIn }
                // A post belongs to the room it was written in. Optional, so a
                // post with no fix still sends — it simply has no room yet.
                let location = model.location.currentCoordinate.map {
                    WriteLocation(latitude: $0.latitude, longitude: $0.longitude,
                                  places: model.placeChain)
                }
                // Optimistic: the sheet closes and the post is on the feed and
                // your profile at once. See `PostActions.publish`.
                model.posts.publish(draft, by: author, at: location)
            }
        }
    }

    #if DEBUG
    /// Opens the screen a recording needs, once the demo world has loaded.
    private func runAutopilot() async {
        guard let scene = Autopilot.scene else { return }
        try? await Task.sleep(for: .seconds(2.5))
        switch scene {
        case .reel:
            guard !model.settings.usesMeadowServer else { return }
            Autopilot.didPlant = false
            if let seed = model.nearbySeeds.first(where: { $0.track.artistName == "M83" }), seed.isLikedByMe {
                await model.toggleLike(seed)
            }
            // Preload catalog results while the map is on screen.
            _ = try? await model.catalog.search(Autopilot.plantQuery, limit: 20)
            try? await Task.sleep(for: .seconds(1.5))
            Autopilot.mark("explore")
            NotificationCenter.default.post(name: Autopilot.orbit, object: nil)
            try? await Task.sleep(for: .seconds(2.7))
            guard !Task.isCancelled else { return }
            let hero = model.nearbySeeds.first { $0.track.artistName == "M83" }
                ?? model.nearbySeeds.first { $0.message != nil && !$0.track.artistName.localizedCaseInsensitiveContains("BTS") }
            if let hero {
                Autopilot.mark("seed")
                model.open(hero)
                try? await Task.sleep(for: .seconds(0.45))
                withAnimation(.spring(response: 0.42, dampingFraction: 0.82)) { model.seedPlayer.set(.page) }
                try? await Task.sleep(for: .seconds(1.1))
                if !hero.isLikedByMe { await model.toggleLike(hero) }
                Autopilot.mark("like")
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { model.seedPlayer.dismiss() }
            }
            try? await Task.sleep(for: .seconds(0.45))
            Autopilot.mark("search")
            showPlant = true
            for _ in 0..<120 {
                guard !Task.isCancelled else { return }
                if Autopilot.didPlant { break }
                try? await Task.sleep(for: .milliseconds(100))
            }
            guard Autopilot.didPlant, !Task.isCancelled else { return }
            try? await Task.sleep(for: .seconds(0.9))
            Autopilot.mark("garden")
            model.selectedTab = .garden
            try? await Task.sleep(for: .seconds(3.6))
            Autopilot.mark("feed")
            model.selectedTab = .feed
            try? await Task.sleep(for: .seconds(4.7))
            Autopilot.mark("return")
            model.selectedTab = .explore
            try? await Task.sleep(for: .seconds(0.5))
            NotificationCenter.default.post(name: Autopilot.orbit, object: nil)
            try? await Task.sleep(for: .seconds(2.4))
            Autopilot.mark("end")
        // `MEADOW_GENRE_FILTER=<genre>` turns the map's genre filter on, for
        // shots of the Map tools button's filter dot.
        case .explore where ProcessInfo.processInfo.environment["MEADOW_GENRE_FILTER"] != nil:
            model.activeGenreFilter = ProcessInfo.processInfo.environment["MEADOW_GENRE_FILTER"]
        case .explore, .inbox, .onboarding, .onboardingV3, .markers, .nameplates, .quests, .compass, .plusCelebration: break
        case .lifecycle: await LifecycleAutopilot.run(model)
        case .funnel: await FunnelAutopilot.run(model)
        case .collect:
            model.location.startSimulation()
            model.collectSession.start(.oneHour)
        case .garden: model.selectedTab = .garden
        case .feed, .activity: model.selectedTab = .feed
        case .profile, .editProfile:
            model.selectedTab = .profile
            // `MEADOW_NAMEPLATE=<id>` puts one on, for header shots.
            if let plate = ProcessInfo.processInfo.environment["MEADOW_NAMEPLATE"] {
                try? await Task.sleep(for: .seconds(2))
                await model.equipNameplate(plate)
            }
        case .plant, .search: showPlant = true
        case .navbar: await runNavbarScene()
        case .pill: await openPillScene()
        case .seed, .expanded: await openSeedScene(page: scene == .expanded)
        }
    }

    /// The `navbar` scene: each tab, then the create button, in one style and
    /// then the other; or only the style flipping, over Settings.
    private func runNavbarScene() async {
        func flip() {
            withAnimation(.smooth(duration: 0.35)) {
                model.settings.navigationBarStyle = barStyle == .separate ? .inBar : .separate
            }
        }
        if ProcessInfo.processInfo.environment["MEADOW_NAVBAR_FLIP"] != nil {
            for _ in 0..<4 {
                try? await Task.sleep(for: .seconds(2.5))
                flip()
            }
            return
        }
        for round in 0..<2 {
            for tab in [AppTab.garden, .feed, .profile, .explore] {
                try? await Task.sleep(for: .seconds(0.9))
                tabSelection.wrappedValue = tab
            }
            try? await Task.sleep(for: .seconds(0.8))
            tabSelection.wrappedValue = barStyle == .inBar ? .plantInBar : .plant
            try? await Task.sleep(for: .seconds(1.6))
            showPlant = false
            model.plantLimitCard = nil
            try? await Task.sleep(for: .seconds(1))
            if round == 0 { flip() }
        }
    }

    /// The busiest nearby seed with a note, so the player has something to say.
    private func busiestNearbySeed() async -> Seed? {
        // The map's seeds arrive after the first location fix, which on a
        // cold simulator can take longer than the delay above.
        for _ in 0..<40 where model.nearbySeeds.isEmpty {
            try? await Task.sleep(for: .milliseconds(250))
        }
        // `MEADOW_SEED_PLANTER=1` skips anonymous seeds, for planter-row shots.
        let needsPlanter = ProcessInfo.processInfo.environment["MEADOW_SEED_PLANTER"] != nil
        return model.nearbySeeds
            .filter { needsPlanter ? $0.planterID != nil && !$0.isTrackWithheld : $0.message != nil }
            .max { $0.likeCount < $1.likeCount }
    }

    /// The `seed` and `expanded` scenes: the busiest nearby seed, opened.
    private func openSeedScene(page: Bool) async {
        let seed = await busiestNearbySeed()
        // A demo world scattered somewhere else has nothing nearby; a
        // collected seed still shows the player.
        if seed == nil, model.collectedSeeds.isEmpty { await model.loadGarden() }
        let needsPlanter = ProcessInfo.processInfo.environment["MEADOW_SEED_PLANTER"] != nil
        if let seed = seed ?? model.collectedSeeds.first(where: { !needsPlanter || $0.planterID != nil }) {
            model.open(seed)
            try? await Task.sleep(for: .seconds(0.7))
            model.seedPlayer.set(page ? .page : .card)
        }
    }

    /// A seed-shaped holder for the pill scene's fixture song.
    private static var pillStandIn: Seed? {
        let blueprint = MockFixtures.nearbyBlueprints[5]
        let here = MockFixtures.torontoAnchor
        return Seed(id: UUID(), planterID: nil, track: MockFixtures.fallbackTrack(for: blueprint),
                    message: nil, latitude: here.latitude, longitude: here.longitude,
                    createdAt: .now, expiresAt: .now.addingTimeInterval(86_400),
                    pickUpCount: 0, likeCount: 0, placeName: nil)
    }

    /// The `pill` scene: a nearby seed's song "playing" in the Music app, the
    /// seed held behind the pill, optionally opened to a larger size.
    private func openPillScene() async {
        let env = ProcessInfo.processInfo.environment
        // With no seed nearby (a simulator with no location yet), a fixture
        // song alone, unplanted, so the pill still shows.
        let found = await busiestNearbySeed()
        guard var seed = found ?? Self.pillStandIn else { return }
        if let artwork = env["MEADOW_PILL_ARTWORK"].flatMap(URL.init(string:)) { seed.track.artworkURL = artwork }
        if let title = env["MEADOW_PILL_TITLE"] { seed.track.title = title }
        // The tinted pill setting, on by default now: `MEADOW_PILL_TINT=0`
        // turns it off, any other value on. Saved like any toggle, so a later
        // run without the variable keeps it.
        if let tint = env["MEADOW_PILL_TINT"], !tint.isEmpty { model.settings.tintedPill = tint != "0" }
        model.mockAppleMusic(seed.track)
        // Unplanted: the Music app's song with no seed behind it, for the leaf.
        guard found != nil, (env["MEADOW_PILL_UNPLANTED"] ?? "").isEmpty else {
            // The plant card is the only larger size an unplanted song has.
            if env["MEADOW_PILL_DETENT"] != nil {
                try? await Task.sleep(for: .seconds(1))
                model.seedPlayer.set(.card)
            }
            return
        }
        model.seedPlayer.open(seed)
        model.seedPlayer.collapseToPill()
        try? await Task.sleep(for: .seconds(1))
        switch env["MEADOW_PILL_DETENT"] {
        case "card": model.seedPlayer.set(.card)
        case "page": model.seedPlayer.set(.page)
        default: break
        }
    }
    #endif

    /// Opens song search, after checking the weekly allowance, so nobody picks
    /// a song only to be blocked at the final step.
    private func startPlanting() {
        // The card, not the search sheet: picking a song and being blocked at
        // the final step is the thing this check exists to prevent.
        if let limit = model.plantLimit() {
            model.plantLimitCard = limit
        } else {
            showPlant = true
        }
    }

    /// Picking the plant "tab" presents a sheet and leaves you where you were,
    /// rather than navigating to an empty destination.
    private var tabSelection: Binding<AppTab> {
        Binding {
            selection
        } set: { newValue in
            if newValue.isCreate, selection.writes {
                showCompose = true
            } else if newValue.isCreate {
                startPlanting()
            } else {
                if newValue != selection {
                    model.analytics.log(.screenViewed,
                                        ["screen": .string(String(describing: newValue))])
                }
                // Re-tapping the current tab changes nothing to observe.
                if newValue == selection { model.seedPlayer.collapseToPill() }
                model.selectedTab = newValue
            }
        }
    }
}

/// Reads how much room the tab bar and home indicator occupy.
///
/// Zero-height and non-interactive: it exists only because tab *content* is
/// inset by the bar, and nothing else in the hierarchy can see that number.
private struct TabBarInsetProbe: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear { model.tabBarInset = geo.safeAreaInsets.bottom }
                .onChange(of: geo.safeAreaInsets.bottom) { _, inset in
                    model.tabBarInset = inset
                }
        }
        .allowsHitTesting(false)
    }
}
