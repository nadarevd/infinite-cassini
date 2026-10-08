import SwiftUI

/// The seed player: one container above the tab bar that plays a song and
/// tells you everything about the seed it came from.
///
/// Four sizes, one object: a pill while music plays, a card once you ask about
/// a seed, a full panel with the conversation, and that same panel grown to the
/// whole screen. It grows in place rather than presenting, so it never becomes
/// two things: the glass you drag is the glass you end up in.
///
/// This file owns the container: its shape at every size, the drag between
/// sizes, and the glass. What each size shows lives in `PlayerPillContent`,
/// `PlayerCardContent` and `PlayerFullContent`.
struct SeedPlayerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Live drag, added to the resting height.
    @State private var drag: CGFloat = 0
    /// The space the player is laid out in, for what has to work out the
    /// geometry outside the body: the drag's end, and the wash's size.
    @State private var screenHeight: CGFloat = 0
    @State private var screenWidth: CGFloat = 0
    /// Ties every size of the container to one glass shape, so the system
    /// morphs it rather than cross-fading two different views.
    @Namespace private var glass
    @State private var comments: [SeedComment] = []
    @State private var loadedCommentsFor: UUID?
    /// Loaded with the comments: the full panel's planter row, and the name a
    /// seed is reported by.
    @State private var planterProfile: UserProfile?
    /// The open repeat song's conversation.
    @State private var repeatThread: RepeatSongThread = .loading
    @State private var openProfile: ProfileRoute?
    /// The colours of the cover on show, for the wash behind the glass.
    @State private var palette = ArtworkPalette.fallback

    /// The Music app song being planted from the plant card.
    @State private var plantTrack: MusicTrack?

    /// `UUID` is not `Identifiable`, and `.sheet(item:)` needs one.
    private struct ProfileRoute: Identifiable { let id: UUID }

    private var player: SeedPlayer { model.seedPlayer }

    /// The track on show. Once a seed is open it is the seed's own: a card
    /// describing one seed under the title of whatever else happens to be
    /// playing described neither.
    private var track: MusicTrack? {
        if player.detent > .pill, let seed = player.seed { return seed.track }
        if player.detent > .pill, let song = player.repeatSong { return song.track }
        return appleTrack ?? model.player.nowPlaying ?? player.seed?.track
    }

    /// The song actually playing, which is what the pill shows: the Music
    /// app's, else a Meadow preview's.
    private var playingTrack: MusicTrack? { appleTrack ?? model.player.nowPlaying }

    /// The Music app's song, while it has the pill rather than a preview.
    private var appleTrack: MusicTrack? { model.appleMusicTrack }

    /// The seed the player *could* open, whether or not it has been opened yet.
    /// A track played from a list carries its seed on the audio player rather
    /// than here, and dragging up should still work in that case. A Music app
    /// song carries your nearest planting of it, if you have one.
    private var openableSeed: Seed? {
        player.seed ?? appleTrack.flatMap(model.nearestPlanting) ?? model.player.nowPlayingSeed
    }

    /// The profile song the player could open, the way `openableSeed` is the
    /// seed. Only while that song is what is playing, and never over a seed.
    private var openableRepeat: RepeatSong? {
        if let song = player.repeatSong { return song }
        guard player.seed == nil, appleTrack == nil,
              let song = model.player.nowPlayingRepeat,
              model.player.isCurrent(song.track) else { return nil }
        return song
    }

    /// A Music app song with no seed behind it: two sizes, and the card offers
    /// to plant it instead of describing a seed that does not exist.
    private var isUnplanted: Bool { appleTrack != nil && openableSeed == nil }

    /// The Music app's song when it can be planted: unplanted, and a store
    /// song (a library-only one has no catalogue id for anyone to play).
    private var plantableAppleTrack: MusicTrack? {
        guard isUnplanted, let appleTrack, appleTrack.provider != .appleMusic else { return nil }
        return appleTrack
    }

    /// The system player posts nothing as a song plays, so its position is
    /// read on a timer, and only while there is a bar on screen to show it.
    private var pollsAppleMusic: Bool {
        appleTrack != nil && player.detent != .hidden && scenePhase == .active
    }

    // MARK: - Geometry

    /// Everything the container's shape depends on, worked out once per frame
    /// from the live drag, so the sizes blend into each other instead of
    /// switching.
    ///
    /// `reach` is how far the top edge sits above the gap over the tab bar;
    /// up to the full size that is simply the panel's height. Past it the same
    /// drag keeps raising the top edge while `expansion` runs 0 → 1 and takes
    /// the panel out to the screen edges, down over the tab bar, and round to
    /// the display's corners, so the expanded size is the panel grown, not a
    /// new surface on top of it.
    private struct Geometry {
        var reach: CGFloat
        var fullReach: CGFloat
        var expandedReach: CGFloat
        var expansion: CGFloat
        var height: CGFloat
        var bottomInset: CGFloat
        var sideInset: CGFloat
        var cornerRadius: CGFloat
    }

    /// The full panel's share of the space above the tab bar. Deliberately not
    /// all of it, so the map stays in view until you ask for more.
    private static let fullShare: CGFloat = 0.74
    /// Close to the display's own corners on current Pro phones, so the
    /// expanded panel reads as the screen rather than a card inside it.
    private static let screenCornerRadius: CGFloat = 55
    /// Figma's 367 of 402: the tab bar's own margins.
    private static let sideMargin: CGFloat = 17.5

    private func geometry(screen: CGFloat) -> Geometry {
        let gap = model.tabBarInset + 8
        let above = max(screen - gap, cardHeight)
        let fullReach = above * Self.fullShare
        let expandedReach = above

        // Down on the pill has nowhere smaller to go: it slides away instead.
        let grows = !(player.detent == .pill && drag < 0)
        // Only a little past the card when the card is the largest size, so
        // a flick up gives rather than opening onto an empty panel.
        let limit = player.allowsFull ? expandedReach : cardHeight + 24
        let reach = min(max(restingReach(full: fullReach, expanded: expandedReach)
                            + (grows ? drag : 0), 0), limit)
        let expansion = min(max((reach - fullReach) / (expandedReach - fullReach), 0), 1)
        // Pill 25 → card 20 → the display's corners, each blended by the same
        // drag that sizes the panel, so the corners never snap.
        let toCard = min(max((reach - pillHeight) / (cardHeight - pillHeight), 0), 1)
        let radius = 25 - 5 * toCard + expansion * (Self.screenCornerRadius - 20)

        return Geometry(reach: reach, fullReach: fullReach, expandedReach: expandedReach,
                        expansion: expansion,
                        height: reach + gap * expansion,
                        bottomInset: gap * (1 - expansion),
                        sideInset: Self.sideMargin * (1 - expansion),
                        cornerRadius: radius)
    }

    /// The width the full panel's content is laid out at: the panel's at the
    /// size it rests at, not the live one.
    ///
    /// Between the full and expanded sizes the panel widens by the tab bar's
    /// margins. Content following it was laid out afresh at a new width on
    /// every frame of the drag (every comment re-wrapped, the composer's text
    /// view re-measured), which was most of what those frames cost. Held at
    /// the resting width it is laid out once per size, centred, and takes the
    /// new width as the drag lands. Mid-drag it is at most `sideMargin` a side
    /// narrower or wider than the panel, inside its own 20pt padding.
    private var contentWidth: CGFloat? {
        guard screenWidth > 0 else { return nil }
        return screenWidth - 2 * (player.detent == .expanded ? 0 : Self.sideMargin)
    }

    /// The one size the wash is drawn at, a little over the largest phone's
    /// screen so it is only ever scaled down. See `surface`.
    private nonisolated static let washSize = CGSize(width: 440, height: 960)

    private func restingReach(full: CGFloat, expanded: CGFloat) -> CGFloat {
        switch player.detent {
        case .full: return full
        case .expanded: return expanded
        default: return player.detent.height ?? full
        }
    }

    /// The status bar and home indicator, which the expanded panel runs under
    /// and its content has to clear. The player is laid out ignoring the safe
    /// area, so it reads them from the window.
    private var windowInsets: UIEdgeInsets {
        (UIApplication.shared.connectedScenes.first as? UIWindowScene)?
            .keyWindow?.safeAreaInsets ?? UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)
    }

    var body: some View {
        GeometryReader { geo in
            let g = geometry(screen: geo.size.height)
            let grows = !(player.detent == .pill && drag < 0)

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                // The container lives *outside* the conditional, on purpose.
                //
                // `GlassEffectContainer` is what coordinates glass transitions;
                // a `glassEffectTransition` can only run if the container
                // outlives the glass child it is animating. With the container
                // inside the `if`, both appeared in the same frame, there was
                // no container to run the transition in, and SwiftUI fell back
                // to a plain fade — which is exactly what it looked like.
                GlassEffectContainer(spacing: 12) {
                    if player.detent != .hidden {
                        surface(g)
                            .frame(height: g.height, alignment: .top)
                            .glassEffect(.regular, in: shape(g))
                            .glassEffectID("seed-player", in: glass)
                            // The glass forming into existence, rather than a
                            // fade. `.matchedGeometry` cannot work here: it
                            // morphs one glass shape into *another in the same
                            // container*, and on first appearance there is no
                            // source to morph from.
                            .glassEffectTransition(.materialize)
                            // Outside the glass, not just the content: glass
                            // resolved in light mode brightens toward white,
                            // and that washed the cover's colours to grey.
                            .environment(\.colorScheme, .dark)
                            .offset(y: grows ? 0 : -drag)
                            .opacity(grows ? 1 : max(0.3, 1 + drag / 120))
                            .accessibilityAction(named: "Close") { close() }
                    }
                }
                .padding(.horizontal, g.sideInset)
                .padding(.bottom, g.bottomInset)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .onChange(of: geo.size, initial: true) { _, size in
                screenHeight = size.height
                screenWidth = size.width
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86),
                   value: player.detent)
        // A sheet, not a `navigationDestination`: the player is an overlay on
        // the tab view and has no navigation stack of its own, so a push would
        // silently do nothing.
        .sheet(item: $openProfile) { route in
            NavigationStack {
                PublicProfileView(userID: route.id)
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
        .sheet(item: $plantTrack) { track in
            NavigationStack {
                DropSeedSheet(track: track) { plantTrack = nil }
            }
        }
        .task(id: player.seed?.id) { await loadComments() }
        .task(id: player.repeatSong?.id) { await loadRepeatThread() }
        // Planting the song makes a seed, and the third size comes back.
        .onChange(of: isUnplanted, initial: true) { _, unplanted in
            player.allowsFull = !unplanted
        }
        // The Music app moved on to another song. A card still describing the
        // last one, planted or not, would be describing the wrong song; a seed
        // opened from the map is left alone, since it never was about the music.
        // What is playing beats what was tapped on the map. Whenever the pill
        // is showing one song and holding a different seed (a new preview
        // started, or a seed was opened over the music and dismissed back to
        // the pill), the seed is let go, so the pill expands into the song it
        // is showing.
        .onChange(of: model.player.nowPlaying?.id) { _, _ in
            player.playbackChanged(to: playingTrack)
        }
        .onChange(of: player.detent) { _, detent in
            if detent == .pill { player.playbackChanged(to: playingTrack) }
        }
        .onChange(of: appleTrack?.id) { old, new in
            guard new != nil, player.detent > .pill,
                  player.seed == nil || player.seed?.track.id == old else { return }
            player.closeSeed(isPlaying: true)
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
        .onChange(of: track?.artworkURL, initial: true) { _, url in
            if let hit = ArtworkPaletteStore.shared.cached(url) { palette = hit }
        }
        .task(id: track?.artworkURL) {
            palette = await ArtworkPaletteStore.shared.palette(for: track?.artworkURL)
        }
    }

    /// A capsule while it is a pill, a rounded rect once it opens, and the
    /// display's own corners once expanded. One shape type throughout, so the
    /// glass interpolates the radius rather than swapping shapes.
    private func shape(_ g: Geometry) -> some Shape {
        RoundedRectangle(cornerRadius: g.cornerRadius, style: .continuous)
    }

    // MARK: - Surface

    /// Glass, then the cover's colours, then a black dimming layer, then
    /// content. Strengths live in `NowPlayingWash`.
    ///
    /// The wash is what makes each seed look like its own song rather than the
    /// same green panel every time. The black over it is what keeps white type
    /// legible on a pale cover — which is also why the panel is dark in light
    /// mode: its text is white by design, not by appearance.
    private func surface(_ g: Geometry) -> some View {
        // Sized to the live height *before* the wash and the clip. The states
        // inside are stacked at their own resting heights, so left to itself
        // the stack is as tall as the largest one present — and the wash and
        // clip used to follow that, painting the whole card (or full panel)
        // the moment it faded in while the glass edge was still following the
        // finger.
        //
        // An overlay on the panel's own rectangle rather than a frame around
        // the content, so the content can never size the panel. While the
        // full content is held at its resting width (`contentWidth`) it can
        // be wider than the panel mid-drag; as the frame's child it widened
        // the surface past the glass, which pushed the wash and the clip off
        // to one side of it.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: g.height)
            .overlay(alignment: .top) { content(g) }
            .background {
                // Held still while a finger is on the panel. The wash steps at
                // 30 fps and the panel follows the finger at the display's
                // rate; both at once reads as judder, and nobody watches the
                // colours drift mid-drag. It resumes from where it stopped.
                //
                // Drawn at one fixed size (`washSize`) and scaled to the
                // panel's. A mesh gradient is laid out in unit space, so this
                // is the same picture; but resized, it was re-rasterised on
                // every frame the panel changed size, and at the expanded
                // sizes that was what dropped frames mid-drag. Scaled, the
                // drag moves a transform instead.
                Color.clear
                    .overlay(alignment: .topLeading) {
                        LavaLampBackground(palette: palette,
                                           isAnimating: player.detent != .hidden && scenePhase == .active
                                               && drag == 0)
                            .frame(width: Self.washSize.width, height: Self.washSize.height)
                    }
                    // Scaled by the size it was actually given, so it fills
                    // the panel exactly whatever the panel's arithmetic.
                    .visualEffect { content, proxy in
                        content.scaleEffect(x: proxy.size.width / Self.washSize.width,
                                            y: proxy.size.height / Self.washSize.height,
                                            anchor: .topLeading)
                    }
                    .opacity(NowPlayingWash.opacity)
                Color.black.opacity(NowPlayingWash.dimming)
            }
            .clipShape(shape(g))
    }

    /// How visible each state's content is at the panel's live height.
    ///
    /// Content used to switch on the committed detent, so a drag grew an empty
    /// panel and the next state only appeared on release. Instead every state
    /// is keyed to how far the live height has travelled between two resting
    /// heights: the pill fades out over the first half of the way to the card,
    /// the card fades in over the last two thirds, and the same again between
    /// the card and the full panel. At each resting size exactly one state is
    /// fully visible. Past the full size nothing fades: the expanded panel is
    /// the full one with more room.
    private struct StageOpacity { var pill: Double; var card: Double; var full: Double }

    private func stageOpacity(_ g: Geometry) -> StageOpacity {
        func progress(from low: CGFloat, to high: CGFloat) -> Double {
            high > low ? Double(min(max((g.reach - low) / (high - low), 0), 1)) : 0
        }
        func ramp(_ value: Double, from start: Double, to end: Double) -> Double {
            min(max((value - start) / (end - start), 0), 1)
        }
        let toCard = progress(from: pillHeight, to: cardHeight)
        // Nothing to grow into without a seed, so the card never fades.
        let toFull = player.allowsFull ? progress(from: cardHeight, to: g.fullReach) : 0
        return StageOpacity(
            pill: 1 - ramp(toCard, from: 0, to: 0.5),
            card: toFull > 0 ? 1 - ramp(toFull, from: 0, to: 0.5) : ramp(toCard, from: 0.3, to: 1),
            full: ramp(toFull, from: 0.2, to: 1))
    }

    private var pillHeight: CGFloat { SeedPlayer.Detent.pill.height ?? 50 }
    private var cardHeight: CGFloat { SeedPlayer.Detent.card.height ?? 186 }

    /// Every state that is at all visible, stacked and pinned to the top.
    ///
    /// Each is laid out at its own resting size, not the live one, so growing
    /// the panel reveals the next state from the top down, the way pulling a
    /// sheet up does, instead of squashing it. Only the committed state takes
    /// touches; the one fading in cannot be tapped half-drawn, and the one
    /// that started the drag stays in the hierarchy so its gesture is never
    /// torn out from under the finger.
    @ViewBuilder
    private func content(_ g: Geometry) -> some View {
        if player.detent != .hidden {
            let handle = dragGesture
            let stage = stageOpacity(g)
            let insets = windowInsets

            ZStack(alignment: .top) {
                if stage.pill > 0 || player.detent == .pill {
                    PlayerPillContent(track: track, seed: openableSeed, repeatSong: openableRepeat,
                                      isPreviewOnly: player.seed == nil && appleTrack == nil
                                          && openableRepeat == nil,
                                      plant: plantableAppleTrack.map { track in { plantTrack = track } })
                        .frame(height: pillHeight)
                        .contentShape(.rect)
                        .onTapGesture(perform: openFromPill)
                        .gesture(handle)
                        .opacity(stage.pill)
                        .allowsHitTesting(player.detent == .pill)
                }

                // Dragging up from the pill previews the seed it will open.
                // Mounted, invisibly, while the pill rests, so the first frames
                // of a drag reveal it rather than build it.
                if let seed = player.seed ?? openableSeed,
                   stage.card > 0 || player.detent == .card || player.detent == .pill {
                    // Figma centres 143pt of content in the 186pt card under 14pt
                    // of grabber, which lands the track row 28.5pt down.
                    PlayerCardContent(seed: seed,
                                      toggleLike: { toggleLike(seed) },
                                      collect: { await collect(seed) })
                        .equatable()
                        .padding(.top, 28.5)
                        .frame(maxWidth: .infinity)
                        .frame(height: cardHeight, alignment: .top)
                        .contentShape(.rect)
                        .gesture(handle)
                        .opacity(stage.card)
                        .allowsHitTesting(player.detent == .card)
                } else if let song = openableRepeat,
                          stage.card > 0 || player.detent == .card || player.detent == .pill {
                    PlayerRepeatCardContent(song: song,
                                            commentCount: player.repeatSong?.id == song.id
                                                ? repeatThread.comments?.count : nil)
                        .equatable()
                        .padding(.top, 28.5)
                        .frame(maxWidth: .infinity)
                        .frame(height: cardHeight, alignment: .top)
                        .contentShape(.rect)
                        .gesture(handle)
                        .opacity(stage.card)
                        .allowsHitTesting(player.detent == .card)
                } else if isUnplanted, let appleTrack,
                          stage.card > 0 || player.detent == .card || player.detent == .pill {
                    PlayerPlantCardContent(track: appleTrack,
                                           plant: { plantTrack = appleTrack })
                        .equatable()
                        .padding(.top, 28.5)
                        .frame(maxWidth: .infinity)
                        .frame(height: cardHeight, alignment: .top)
                        .contentShape(.rect)
                        .gesture(handle)
                        .opacity(stage.card)
                        .allowsHitTesting(player.detent == .card)
                }

                // Mounted while the card rests, for the same reason: the full
                // panel carries the thread, and building it on the frame it
                // first fades in was the hitch halfway from card to full.
                if let seed = player.seed, stage.full > 0 || player.detent >= .card {
                    PlayerFullContent(seed: seed,
                                      planter: planterProfile?.id == seed.planterID ? planterProfile : nil,
                                      comments: comments,
                                      handle: handle,
                                      openPlanter: { seed.planterID.map { openProfile = ProfileRoute(id: $0) } },
                                      toggleLike: { toggleLike(seed) },
                                      collect: { await collect(seed) },
                                      send: { await send($0, to: seed) },
                                      hideAuthor: { author in comments.removeAll { $0.authorID == author } },
                                      hideSeed: { player.dismiss() },
                                      onScrollOffset: scrolled,
                                      expansion: g.expansion)
                        // Equatable, and the width held: see `contentWidth`.
                        .equatable()
                        .frame(width: contentWidth)
                        // Clear of the status bar and home indicator as the
                        // panel grows under them.
                        .padding(.top, insets.top * g.expansion)
                        .padding(.bottom, insets.bottom * g.expansion)
                        // Its own full size while it is being revealed, then
                        // the live height, so expanding lengthens the thread
                        // rather than stretching anything.
                        .frame(height: max(g.fullReach, g.height), alignment: .top)
                        .opacity(stage.full)
                        .allowsHitTesting(player.detent >= .full)
                } else if let song = player.repeatSong, stage.full > 0 || player.detent >= .card {
                    PlayerRepeatFullContent(song: song,
                                            thread: repeatThread,
                                            handle: handle,
                                            openOwner: { openProfile = ProfileRoute(id: song.owner.id) },
                                            send: { await send($0, on: song) },
                                            hideAuthor: { author in hideRepeatAuthor(author) },
                                            onScrollOffset: scrolled,
                                            expansion: g.expansion)
                        .equatable()
                        .frame(width: contentWidth)
                        .padding(.top, insets.top * g.expansion)
                        .padding(.bottom, insets.bottom * g.expansion)
                        .frame(height: max(g.fullReach, g.height), alignment: .top)
                        .opacity(stage.full)
                        .allowsHitTesting(player.detent >= .full)
                }

                if max(stage.card, stage.full) > 0 {
                    grabber
                        .padding(.top, insets.top * g.expansion)
                        .opacity(max(stage.card, stage.full))
                }
            }
        }
    }

    /// 144×5, centred in Figma's 20pt home-indicator slot 2pt from the top.
    private var grabber: some View {
        Capsule()
            .fill(.white)
            .frame(width: 144, height: 5)
            .padding(.top, 9.5)
            .accessibilityHidden(true)
    }

    // MARK: - Actions

    /// The pill is the way in; above it, the content is a drag handle, not a
    /// second control.
    private func openFromPill() {
        if player.isDescribing {
            player.tapped()
        } else if let song = openableRepeat {
            // Played from a profile: opens like a seed, with no place to show.
            player.open(song)
        } else if let seed = openableSeed {
            // Played from a row, or in the Music app, rather than opened from
            // the map — the seed is known, it just was not what started the
            // interaction.
            player.open(seed)
        } else if isUnplanted {
            player.set(.card)
        }
    }

    /// What the old ✕ did, for VoiceOver and Voice Control now that closing is
    /// a swipe: an open seed closes back to the music, and the pill stops it.
    private func close() {
        if player.isDescribing, player.detent > .pill {
            player.closeSeed(isPlaying: model.player.isPlaying || appleTrack != nil)
        } else {
            model.player.stop()
            model.releaseAppleMusicPill()
            player.dismiss()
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
    /// geometry afresh when it ends: the panels it is handed to skip
    /// re-evaluation while only their frame changes, so they keep the copy
    /// they were first given.
    private var dragGesture: some Gesture {
        // `.global`, not the default `.local`. The panel is anchored to the
        // bottom, so growing it moves its top edge — and the grab area with it,
        // right out from under the finger. Measured locally, that movement gets
        // folded back into the next translation, which is a feedback loop and
        // reads as a shake. Screen space cannot move.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                // Up is negative, and up grows the panel.
                drag = value.translation.height * -1
                // A song with no seed and nothing to plant has no card, so the
                // pill only moves down (to dismiss). Growing it would show an
                // empty panel that springs back on release.
                if player.detent == .pill, !canGrowFromPill { drag = min(drag, 0) }
            }
            .onEnded { value in
                let g = geometry(screen: screenHeight)
                let ended = g.reach

                // Velocity decides as much as position: a firm flick should
                // land where it was thrown, not where the finger stopped.
                let velocity = value.predictedEndTranslation.height - value.translation.height
                let target: SeedPlayer.Detent

                if pillDismissal(velocity: velocity) {
                    target = .hidden
                } else if velocity < -60 {
                    // Dragging up always opens what there is to open.
                    if player.detent >= .full {
                        target = .expanded
                    } else if player.detent == .card {
                        target = player.allowsFull ? .full : .card
                    } else if let seed = openableSeed {
                        player.open(seed)
                        target = .card
                    } else if let song = openableRepeat {
                        player.open(song)
                        target = .card
                    } else if isUnplanted {
                        target = .card
                    } else {
                        target = .pill
                    }
                } else if velocity > 60 {
                    target = step(down: player.detent)
                } else {
                    target = nearest(to: ended, g)
                }

                // Both in one transaction. Clearing the drag outside it made
                // the panel collapse to its old height for a frame and then
                // animate up from there.
                withAnimation(reduceMotion ? nil
                              : .spring(response: 0.34, dampingFraction: 0.84)) {
                    drag = 0
                    commit(target)
                }
            }
    }

    /// Whether the pill has anything bigger to become.
    private var canGrowFromPill: Bool { openableSeed != nil || openableRepeat != nil || isUnplanted }

    /// Swiping the pill away is how it closes — there is no ✕. Past 40pt or a
    /// downward flick; anything less springs back, so brushing it while
    /// reaching for the tab bar does not cut the music.
    private func pillDismissal(velocity: CGFloat) -> Bool {
        player.detent == .pill && (drag < -40 || velocity > 60)
    }

    private func step(down current: SeedPlayer.Detent) -> SeedPlayer.Detent {
        switch current {
        case .expanded: return .full
        case .full: return .card
        case .card: return model.hasMusicForPill ? .pill : .hidden
        default:    return .hidden
        }
    }

    private func nearest(to reach: CGFloat, _ g: Geometry) -> SeedPlayer.Detent {
        var candidates: [(SeedPlayer.Detent, CGFloat)] = []
        if model.hasMusicForPill { candidates.append((.pill, pillHeight)) }
        let describable = openableSeed != nil || openableRepeat != nil
        if describable || isUnplanted { candidates.append((.card, cardHeight)) }
        if describable, player.allowsFull {
            candidates.append((.full, g.fullReach))
            candidates.append((.expanded, g.expandedReach))
        }
        return candidates.min { abs($0.1 - reach) < abs($1.1 - reach) }?.0 ?? .hidden
    }

    /// Scrolling the thread is the other way between the two largest sizes.
    ///
    /// A scroll view and a drag cannot share one finger cleanly, so this does
    /// not track it: reading the comments on from the full panel expands it
    /// with a spring, and pulling down at the top of the thread brings it back.
    private func scrolled(_ offset: CGFloat) {
        let spring: Animation? = reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86)
        if player.detent == .full, offset > 16 {
            withAnimation(spring) { player.set(.expanded) }
        } else if player.detent == .expanded, offset < -70 {
            withAnimation(spring) { player.set(.full) }
        }
    }

    private func commit(_ target: SeedPlayer.Detent) {
        // A card with no seed would render a header and four missing numbers.
        if target > .pill, !player.isDescribing {
            if let seed = openableSeed {
                player.open(seed)
            } else if let song = openableRepeat {
                player.open(song)
            }
        }
        if target == .hidden {
            model.player.stop()
            model.releaseAppleMusicPill()
            player.dismiss()
        } else {
            player.set(target)
        }
    }

    // MARK: - Comments

    private func loadComments() async {
        guard let seed = player.seed, loadedCommentsFor != seed.id else { return }
        loadedCommentsFor = seed.id
        comments = (try? await model.backend.comments(for: seed.id)) ?? []
        // A deleted planter has no profile to fetch; asking would only fail.
        guard let planterID = seed.planterID else { planterProfile = nil; return }
        planterProfile = try? await model.backend.profile(planterID)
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

    private func send(_ text: String, to seed: Seed) async -> Bool {
        do {
            let comment = try await model.backend.addComment(text, to: seed.id)
            comments.append(comment)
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
#Preview("Full") { SeedPlayerPreview(detent: .full) }
#endif
