import SwiftUI

/// The seed player: one object that plays a song and tells you everything
/// about the seed it came from.
///
/// Three sizes: a pill while music plays, a card once you ask about a seed,
/// and the page with the conversation. The pill is the tab bar's accessory
/// (`NowPlayingAccessory`); the card and the page are this overlay, which
/// grows out of the pill's frame rather than presenting, so it never becomes
/// two things: the glass you drag is the glass you end up in.
///
/// This file owns the state, the layers and what they do. The live shape and
/// the drag between sizes are `PlayerPanel` and `PlayerTravel`; what each size
/// shows lives in `PlayerPillContent`, `PlayerCardContent` and
/// `PlayerPageContent`.
struct SeedPlayerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// The space the player is laid out in, for the drag's end, which works
    /// out the geometry outside the body.
    @State private var screen: CGSize = .zero
    /// Ties every size of the container to one glass shape, so the system
    /// morphs it rather than cross-fading two different views.
    @Namespace private var glass
    @State private var comments: [SeedComment] = []
    /// The seed `comments` belong to, once they loaded; nil while loading or after a failure.
    @State private var commentsFor: UUID?
    /// The seed whose planter fetch failed, so the row says "Planter" rather than loading.
    @State private var planterFailedFor: UUID?
    /// Loaded with the comments: the page's planter row, and the name a seed
    /// is reported by.
    @State private var planterProfile: UserProfile?
    /// The open repeat song's conversation.
    @State private var repeatThread: RepeatSongThread = .loading
    @State private var openProfile: ProfileRoute?
    /// The store id of the last Music app song with a track, for telling a
    /// real song change from a nameless gap (see `musicMovedOn`).
    @State private var lastAppleSong: String?

    /// `UUID` is not `Identifiable`, and `.sheet(item:)` needs one.
    private struct ProfileRoute: Identifiable { let id: UUID }

    private var player: SeedPlayer { model.seedPlayer }

    /// The track on show. Once a seed is open it is the seed's own: a card
    /// describing one seed under the title of whatever else happens to be
    /// playing described neither.
    private var track: MusicTrack? {
        if player.detent > .pill, let seed = player.seed { return seed.track }
        if player.detent > .pill, let song = player.repeatSong { return song.track }
        return model.playingTrack ?? player.seed?.track
    }

    /// The Music app's song, while it has the pill rather than a preview.
    private var appleTrack: MusicTrack? { model.appleMusicTrack }

    /// The system player posts nothing as a song plays, so its position is
    /// read on a timer, and only while the card or page shows it. The pill
    /// shows no position.
    private var pollsAppleMusic: Bool {
        appleTrack != nil && player.detent > .pill && scenePhase == .active
    }

    /// The status bar and home indicator, which the page runs under and its
    /// content has to clear. The player is laid out ignoring the safe area, so
    /// it reads them from the window.
    private var windowInsets: UIEdgeInsets {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?
            .keyWindow?.safeAreaInsets ?? UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
    }

    private func travel(in size: CGSize) -> PlayerTravel {
        PlayerTravel(screen: size, accessory: player.accessory, tabBarInset: model.tabBarInset,
                     cardHeight: player.cardHeight)
    }

    /// The sizes there is something to show at, lowest first.
    private func stops(_ travel: PlayerTravel) -> [SeedPlayer.Stop] {
        let describable = model.openableSeed != nil || model.openableRepeat != nil
        var stops: [SeedPlayer.Stop] = []
        if model.hasMusicForPill { stops.append(.init(detent: .pill, height: travel.pill.height)) }
        if describable || model.isUnplantedNowPlaying { stops.append(.init(detent: .card, height: travel.card.height)) }
        if describable, player.allowsPage { stops.append(.init(detent: .page, height: travel.page.height)) }
        return stops
    }

    var body: some View {
        GeometryReader { geo in
            let travel = travel(in: geo.size)
            let stops = stops(travel)
            let handle = dragGesture
            let insets = windowInsets

            PlayerPanel(travel: travel, detent: player.detent,
                        limit: stops.last?.detent == .page ? travel.page.height : travel.card.height + 24,
                        sinks: stops.first?.detent == .card,
                        palette: player.palette, drag: player.drag, topInset: insets.top,
                        glass: glass, close: close) {
                NowPlayingPill(isInline: player.accessory?.isInline == true)
            } card: {
                if player.detent >= .pill { cardLayer(handle) }
            } page: {
                // Mounted, invisibly, while the card rests, so the first
                // frames of a drag up reveal the page rather than build it.
                if player.detent >= .card {
                    pageLayer().padding(.top, insets.top).padding(.bottom, insets.bottom)
                }
            }
            .onChange(of: geo.size, initial: true) { _, size in screen = size }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86),
                   value: player.detent)
        // A sheet, not a `navigationDestination`: the player is an overlay on
        // the tab view and has no navigation stack of its own, so a push would
        // silently do nothing.
        .sheet(item: $openProfile) { route in
            NavigationStack {
                PublicProfileView(userID: route.id)
                    .environment(\.openFullProfile) { id in
                        openProfile = nil
                        model.openFullProfile(id)
                    }
                    // A profile reached from here is modal and has no back
                    // button. Drag-to-dismiss does not save it either: the
                    // profile's own scroll view bounces at the top for
                    // pull-to-refresh, so it swallows the downward drag before
                    // the sheet can read it as a dismiss. Hence an explicit
                    // way out.
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Close", systemImage: "xmark") { openProfile = nil }
                        }
                    }
            }
        }
        .sheet(item: Bindable(player).planting, onDismiss: { model.plantFlowClosed() }) { track in
            NavigationStack {
                DropSeedSheet(track: track) { player.planting = nil }
            }
        }
        .onChange(of: player.planting != nil) { _, open in if open { model.plantFlowOpened(surface: "player") } }
        .task(id: player.seed?.id) { await loadComments() }
        .task(id: player.repeatSong?.id) { await loadRepeatThread() }
        // Planting the song makes a seed, and the page comes back.
        .onChange(of: model.isUnplantedNowPlaying, initial: true) { _, unplanted in
            player.allowsPage = !unplanted
        }
        // What is playing beats what was tapped on the map. Whenever the pill
        // is showing one song and holding a different seed (a new preview
        // started, or a seed was opened over the music and dismissed back to
        // the pill), the seed is let go, so the pill opens the song it shows.
        .onChange(of: model.player.nowPlaying?.id) { _, _ in
            player.playbackChanged(to: model.playingTrack)
        }
        .onChange(of: player.detent) { _, detent in
            if detent == .pill { player.playbackChanged(to: model.playingTrack) }
        }
        // The Music app moved on to another song. A card still describing the
        // last one, planted or not, would be describing the wrong song, so it
        // lets that one go and stays open for the new one (next and back on
        // the card are pressed to keep looking). A seed opened from the map is
        // left alone, since it never was about the music.
        // By store id, as `AppModel.isAppleMusic` matches a seed to the song,
        // and against the last song that had one: a streamed song can pass
        // through a moment with no track, and that gap is not a song.
        .onChange(of: appleTrack?.providerTrackID, initial: true) { _, new in
            guard let new else { return }
            defer { lastAppleSong = new }
            guard let old = lastAppleSong, old != new else { return }
            musicMovedOn(from: old)
        }
        .task(id: pollsAppleMusic) {
            guard pollsAppleMusic else { return }
            while !Task.isCancelled {
                model.systemMusic.refreshElapsed()
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        // The cached palette first and synchronously, so reopening a seed paints
        // its own colours on the first frame instead of flashing green.
        // The cover actually shown: for the Music app's song that can be the
        // system player's own artwork (`AppModel.artworkURL(for:)`).
        .onChange(of: model.artworkURL(for: track), initial: true) { _, url in
            if let hit = ArtworkPaletteStore.shared.cached(url) { player.palette = hit }
        }
        .task(id: model.artworkURL(for: track)) {
            player.palette = await ArtworkPaletteStore.shared.palette(for: model.artworkURL(for: track))
        }
    }

    // MARK: - Layers

    /// The card for whatever the player could open: a seed, a profile's
    /// repeat song, or a Music app song to plant. Mounted while the pill rests
    /// too, so a drag up from the pill reveals it rather than builds it.
    /// Figma centres 143pt of content in the 186pt card under 14pt of grabber,
    /// which lands the track row 28.5pt down.
    private func cardLayer(_ handle: some Gesture) -> some View {
        let remote = model.isAppleMusic(cardTrack)
        return VStack(spacing: 0) {
            if remote {
                // The Music app's card: the song and its remote, the volume
                // with them, then what to do with the song, each group apart.
                cardContent(.media)
                    .padding(.top, 28.5)
                    .contentShape(.rect)
                    .gesture(handle)
                // Outside the drag, on purpose: the volume is a UIKit slider,
                // and the card's drag recognising a sideways slide would
                // cancel it. Hence the card drawn in two halves around it.
                if showsCardVolume, !AudioRoute.shared.isAirPlay {
                    SystemVolumeRow(topInset: 8)
                        .padding(.horizontal, 24)
                }
                cardContent(.actions)
                    .padding(.top, 16)
                    .contentShape(.rect)
                    .gesture(handle)
            } else {
                cardContent(.all)
                    .padding(.top, 28.5)
                    .contentShape(.rect)
                    .gesture(handle)
            }
        }
            // Figma's 14.5pt under the stats, a little more under the plant
            // button, and measured at its natural height so the card grows
            // when larger text needs it.
            .padding(.bottom, remote ? 18 : 14.5)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                player.cardHeight = max(PlayerTravel.cardHeight, height)
            }
    }

    /// The track the card describes, as `cardContent` picks it.
    private var cardTrack: MusicTrack? {
        model.openableSeed?.track ?? model.openableRepeat?.track ?? appleTrack
    }

    /// The Music app's volume at the foot of its card. Not on the shortest
    /// phones, where the card with the transport is already a third of the
    /// screen; the side buttons do the same job.
    private var showsCardVolume: Bool {
        model.isAppleMusic(cardTrack) && screen.height >= 700
    }

    @ViewBuilder
    private func cardContent(_ part: PlayerCardPart) -> some View {
        if let seed = model.openableSeed {
            PlayerCardContent(seed: seed,
                              toggleLike: { toggleLike(seed) },
                              collect: { await collect(seed) },
                              part: part)
                .equatable()
        } else if let song = model.openableRepeat {
            PlayerRepeatCardContent(song: song,
                                    commentCount: player.repeatSong?.id == song.id
                                        ? repeatThread.comments?.count : nil)
                .equatable()
        } else if model.isUnplantedNowPlaying, let appleTrack {
            PlayerPlantCardContent(track: appleTrack,
                                   plant: { model.plantFromPlayer(appleTrack) },
                                   isStale: model.systemMusic.isTrackStale,
                                   part: part)
                .equatable()
        }
    }

    /// The page, laid out once at the screen's size and clear of the status
    /// bar and home indicator, which it runs under.
    @ViewBuilder
    private func pageLayer() -> some View {
        if let seed = player.seed {
            PlayerPageContent(seed: seed,
                              planter: planterProfile?.id == seed.planterID ? planterProfile : nil,
                              planterFailed: planterFailedFor == seed.id,
                              commentsLoaded: commentsFor == seed.id,
                              comments: commentsFor == seed.id ? comments : [],
                              openPlanter: { seed.planterID.map { openProfile = ProfileRoute(id: $0) } },
                              toggleLike: { toggleLike(seed) },
                              collect: { await collect(seed) },
                              send: { await send($0, replyingTo: $1, to: seed) },
                              hideAuthor: { author in comments.removeAll { $0.authorID == author } },
                              hideSeed: { player.dismiss() },
                              onScrollOffset: scrolled)
                .equatable()
        } else if let song = player.repeatSong {
            PlayerRepeatPageContent(song: song,
                                    thread: repeatThread,
                                          openOwner: { openProfile = ProfileRoute(id: song.owner.id) },
                                    send: { await send($0, on: song) },
                                    hideAuthor: { author in hideRepeatAuthor(author) },
                                    onScrollOffset: scrolled)
                .equatable()
        }
    }

    // MARK: - Actions

    /// What the old ✕ did, for VoiceOver and Voice Control now that closing is
    /// a swipe: an open seed closes back to the music, and the pill stops it.
    private func close() {
        if player.isDescribing, player.detent > .pill {
            player.closeSeed(isPlaying: model.player.isPlaying || appleTrack != nil)
        } else {
            model.stopNowPlaying()
        }
    }

    private func toggleLike(_ seed: Seed) {
        Task {
            await model.toggleLike(seed)
            player.update {
                $0.isLikedByMe.toggle()
                $0.likeCount = max(0, $0.likeCount + ($0.isLikedByMe ? 1 : -1))
            }
        }
    }

    private func collect(_ seed: Seed) async {
        // `markCollected` keeps the player in step; `.alreadyCollected` is
        // the catch for a copy that was stale anyway.
        guard await model.collect(seed) == .alreadyCollected else { return }
        player.update { $0.isCollectedByMe = true }
    }

    // MARK: - Drag

    /// Built from nothing that changes during the drag, and working out the
    /// geometry afresh when it ends: the layers it is handed to skip
    /// re-evaluation while only the panel moves, so they keep the copy they
    /// were first given.
    /// The card follows the Music app to its new song, unless it shows
    /// something that was never about that music: a seed from the map, or a
    /// profile's repeat song.
    private func musicMovedOn(from old: String) {
        guard player.detent > .pill else { return }
        if let seed = player.seed, seed.track.providerTrackID != old { return }
        if let song = player.repeatSong, song.track.providerTrackID != old { return }
        player.songChanged()
        if let seed = model.openableSeed {
            // Opened properly, not only drawn: its comments and planter
            // load, and Close goes back to the music rather than stopping it.
            player.open(seed)
        } else if !model.pillOpensCard {
            player.set(.pill)
        }
    }

    private var dragGesture: some Gesture {
        // `.global`, not the default `.local`. The panel is anchored to the
        // bottom, so growing it moves its top edge — and the grab area with it,
        // right out from under the finger. Measured locally, that movement gets
        // folded back into the next translation, which is a feedback loop and
        // reads as a shake. Screen space cannot move.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                // A scrub on the card's bar is not a card drag.
                guard !player.drag.isScrubbing else {
                    if player.drag.offset != 0 { player.drag.offset = 0 }
                    return
                }
                // Up is negative, and up grows the panel.
                player.drag.offset = -value.translation.height
            }
            .onEnded { value in
                guard !player.drag.isScrubbing else {
                    player.drag.offset = 0
                    return
                }
                let travel = travel(in: screen)
                // Velocity decides as much as position: a firm flick should
                // land where it was thrown, not where the finger stopped.
                let velocity = value.predictedEndTranslation.height - value.translation.height
                let target = SeedPlayer.settle(from: player.detent,
                                               height: travel.height(at: player.detent) + player.drag.offset,
                                               velocity: velocity, stops: stops(travel))
                // Both in one transaction. Clearing the drag outside it made
                // the panel collapse to its old height for a frame and then
                // animate up from there.
                withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.84)) {
                    player.drag.offset = 0
                    commit(target)
                }
            }
    }

    /// Pulling down at the top of the page's thread returns to the card. A
    /// scroll view and a drag cannot share one finger cleanly, so this does
    /// not track the finger: it springs once the pull passes 70pt.
    private func scrolled(_ offset: CGFloat) {
        guard player.detent == .page, offset < -70 else { return }
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86)) {
            player.set(.card)
        }
    }

    private func commit(_ target: SeedPlayer.Detent) {
        // A card with no seed would render a header and four missing numbers.
        if target > .pill, !player.isDescribing {
            if let seed = model.openableSeed {
                player.open(seed)
            } else if let song = model.openableRepeat {
                player.open(song)
            }
        }
        if target == .hidden {
            model.stopNowPlaying()
        } else {
            player.set(target)
        }
    }

    // MARK: - Comments

    private func loadComments() async {
        guard let seed = player.seed else { return }
        // Never leave the previous seed's thread or author under this one
        // while it loads.
        if commentsFor != seed.id { comments = []; commentsFor = nil }
        if planterProfile?.id != seed.planterID { planterProfile = nil }
        if planterFailedFor != seed.id { planterFailedFor = nil }
        async let thread: Void = loadThread(of: seed)
        async let author: Void = loadPlanter(of: seed)
        _ = await (thread, author)
    }

    /// `.task(id:)` cancels a load when the player moves to another seed. A
    /// cancelled load writes nothing, and a failed one is not marked loaded,
    /// so either is retried on the next open. (Marking first and swallowing
    /// the cancel with `try?` once left the planter nil for good: a blank
    /// avatar with badges and no name.)
    private func loadThread(of seed: Seed) async {
        guard commentsFor != seed.id else { return }
        let fetched = try? await model.backend.comments(for: seed.id)
        guard !Task.isCancelled, player.seed?.id == seed.id else { return }
        comments = fetched ?? []
        commentsFor = fetched == nil ? nil : seed.id
    }

    /// Assigned as soon as its own fetch returns, not after the comments.
    private func loadPlanter(of seed: Seed) async {
        // A deleted planter has no profile to fetch; asking would only fail.
        guard let id = seed.planterID, planterProfile?.id != id else { return }
        let profile = await Self.fetchPlanter(id, model.backend)
        guard !Task.isCancelled, player.seed?.id == seed.id else { return }
        planterProfile = profile
        planterFailedFor = profile == nil ? seed.id : nil
    }

    /// The planter's profile, nil for a deleted account or a failed fetch.
    private static func fetchPlanter(_ id: UUID?, _ backend: any MeadowBackend) async -> UserProfile? {
        guard let id else { return nil }
        return try? await backend.profile(id)
    }

    /// A repeat song's thread. `unavailable` while the server has none (024),
    /// which the panel shows as a note rather than an error.
    private func loadRepeatThread() async {
        guard let song = player.repeatSong else { return }
        repeatThread = .loading
        do {
            repeatThread = .loaded(try await model.backend.comments(on: song))
        } catch is CancellationError {
            return
        } catch MeadowBackendError.unsupported {
            repeatThread = .unavailable
        } catch {
            repeatThread = .failed
        }
    }

    private func send(_ text: String, on song: RepeatSong) async -> Bool {
        do {
            let comment = try await model.backend.addComment(text, on: song)
            if case .loaded(let comments) = repeatThread, player.repeatSong?.id == song.id {
                repeatThread = .loaded(comments + [comment])
            }
            return true
        } catch MeadowBackendError.unsupported {
            repeatThread = .unavailable
            return false
        } catch {
            model.toasts.error(error.localizedDescription)
            return false
        }
    }

    private func hideRepeatAuthor(_ author: UUID) {
        guard case .loaded(let comments) = repeatThread else { return }
        repeatThread = .loaded(comments.filter { $0.authorID != author })
    }

    private func send(_ text: String, replyingTo reply: CommentReply?, to seed: Seed) async -> Bool {
        do {
            let comment = try await model.backend.addComment(text, to: seed.id, replyingTo: reply)
            if commentsFor == seed.id {
                comments.append(comment)
            } else {
                // The thread never loaded, so an append would land in a list
                // that is not shown. Retry the load, which now includes the
                // new comment; if that fails too, show what is known.
                await loadThread(of: seed)
                if commentsFor != seed.id, player.seed?.id == seed.id {
                    comments = [comment]
                    commentsFor = seed.id
                }
            }
            player.update { $0.commentCount += 1 }
            return true
        } catch {
            model.toasts.error(error.localizedDescription)
            return false
        }
    }
}

// MARK: - Previews

#if DEBUG
/// The demo world's M83 seed, standing still. No artwork or preview URL, so a
/// preview renders offline with the fallback palette and no play button.
private let previewSeed: Seed = {
    let blueprint = MockFixtures.nearbyBlueprints[5]
    var track = MockFixtures.fallbackTrack(for: blueprint)
    track.externalURL = URL(string: "https://music.apple.com/song/1440873107")
    let here = MockFixtures.torontoAnchor
    return Seed(id: UUID(), planterID: UUID(), track: track, message: blueprint.message,
                latitude: here.latitude, longitude: here.longitude,
                createdAt: .now.addingTimeInterval(-blueprint.ageHours * 3600),
                expiresAt: .now.addingTimeInterval(9 * 86_400),
                pickUpCount: blueprint.pickUps, likeCount: blueprint.likes,
                placeName: "Trinity Bellwoods")
}()

/// The player over a stand-in for the map, opened to `detent`.
private struct SeedPlayerPreview: View {
    var detent: SeedPlayer.Detent
    @State private var model = AppModel()

    var body: some View {
        SeedPlayerView()
            .padding(.bottom, 24)
            .background(LinearGradient(colors: [.mint.opacity(0.4), .gray.opacity(0.3)],
                                       startPoint: .top, endPoint: .bottom))
            .environment(model)
            .task {
                model.seedPlayer.open(previewSeed)
                model.seedPlayer.set(detent)
            }
    }
}

/// The player showing a Music app song, as `SystemMusicNowPlaying` would
/// report it. Planted opens the demo seed of the same song, which is what the
/// pill does with your nearest planting; unplanted is a song with no seed, so
/// the card offers to plant it and there is no third size.
private struct AppleMusicPreview: View {
    var planted: Bool
    @State private var model = AppModel()

    var body: some View {
        SeedPlayerView()
            .padding(.bottom, 24)
            .background(LinearGradient(colors: [.pink.opacity(0.35), .gray.opacity(0.3)],
                                       startPoint: .top, endPoint: .bottom))
            .environment(model)
            .task {
                if planted {
                    model.mockAppleMusic(previewSeed.track)
                    model.seedPlayer.open(previewSeed)
                } else {
                    model.mockAppleMusic(MusicTrack(provider: .previewCatalog, providerTrackID: "1",
                                                    title: "Unplanted Song", artistName: "Someone New"))
                    model.seedPlayer.set(.card)
                }
            }
    }
}

#Preview("Apple Music, planted") { AppleMusicPreview(planted: true) }
#Preview("Apple Music, unplanted") { AppleMusicPreview(planted: false) }
#Preview("Pill") { SeedPlayerPreview(detent: .pill) }
#Preview("Card") { SeedPlayerPreview(detent: .card) }
#Preview("Page") { SeedPlayerPreview(detent: .page) }
#endif
