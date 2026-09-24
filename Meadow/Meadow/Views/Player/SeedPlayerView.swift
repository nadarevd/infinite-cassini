import SwiftUI

/// The seed player: one container above the tab bar that plays a song and
/// tells you everything about the seed it came from.
///
/// Three sizes, one object. A pill while music plays, a card once you ask about
/// a seed, and a full sheet-sized panel when you drag it up. It grows in place
/// rather than presenting — so the map you are standing on stays visible and
/// stays interactive underneath, which is the whole reason the seed sheet was
/// wrong for this.
struct SeedPlayerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Live drag, added to the resting height.
    @State private var drag: CGFloat = 0
    /// Ties every size of the container to one glass shape, so the system
    /// morphs it rather than cross-fading two different views.
    @Namespace private var glass
    @State private var comments: [SeedComment] = []
    @State private var draft = ""
    @State private var isSending = false
    @State private var loadedCommentsFor: UUID?
    /// Loaded with the comments so the seed can be reported by name.
    @State private var planterProfile: UserProfile?
    @State private var openProfile: ProfileRoute?

    /// `UUID` is not `Identifiable`, and `.sheet(item:)` needs one.
    private struct ProfileRoute: Identifiable { let id: UUID }
    @FocusState private var writing: Bool

    private var player: SeedPlayer { model.seedPlayer }
    private var track: MusicTrack? { model.player.nowPlaying ?? player.seed?.track }

    /// The seed the player *could* open, whether or not it has been opened yet.
    /// A track played from a list carries its seed on the audio player rather
    /// than here, and dragging up should still work in that case.
    private var openableSeed: Seed? { player.seed ?? model.player.nowPlayingSeed }

    /// How far the panel may grow. Deliberately not the whole screen — the map
    /// staying visible above it is what makes this different from a sheet.
    private func maxHeight(_ available: CGFloat) -> CGFloat { available * 0.74 }

    private func restingHeight(_ available: CGFloat) -> CGFloat {
        player.detent.height ?? maxHeight(available)
    }

    var body: some View {
        GeometryReader { geo in
            let resting = restingHeight(geo.size.height)
            // `drag` is positive upward, and upward *grows* the panel. This
            // read `resting - drag`, so dragging up shrank the container to
            // nothing while the release still committed the right size — hence
            // "flies down, then pops up".
            let height = min(max(resting + drag, 0), maxHeight(geo.size.height))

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
                        panel(height: height, available: geo.size.height)
                            // `.center` as a pill, `.top` once it opens. This
                            // is the frame that owns the height, so aligning
                            // the inner stack did nothing while this said
                            // `.top` — the content sat at the top of the box
                            // and left the gap underneath.
                            .frame(height: height,
                                   alignment: player.detent == .pill ? .center : .top)
                            .glassEffect(material, in: shape)
                            .glassEffectID("seed-player", in: glass)
                            // The glass forming into existence, rather than a
                            // fade. `.matchedGeometry` cannot work here: it
                            // morphs one glass shape into *another in the same
                            // container*, and on first appearance there is no
                            // source to morph from.
                            .glassEffectTransition(.materialize)
                    }
                }
                .padding(.horizontal, player.detent == .pill ? 16 : 12)
                // Clearance is owned by `RootView`, which measures the tab bar
                // rather than guessing at it.
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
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
        .task(id: player.seed?.id) { await loadComments() }
    }

    /// The container's material — the one knob for how transparent it reads.
    ///
    /// It changes with size, on purpose: **the clearer the glass, the less
    /// content it can carry.**
    ///
    /// As a pill it is `.clear`, which is the closest match to the tab bar
    /// directly underneath — `.regular` there is visibly darker and frostier
    /// than the bar. Opened, it covers most of the screen and has to hold a
    /// note, a stats row and a conversation, and `.clear` at that size put the
    /// planter's message on top of album art.
    ///
    /// `.interactive()` throughout is what makes it Liquid Glass rather than a
    /// flat material: the specular highlight and the lensing that responds to
    /// what is behind it and to touch.
    ///
    /// Note this cannot be made *identical* to the tab bar: that bar is drawn
    /// by UIKit with the system's own material, and `glassEffect` is the
    /// closest SwiftUI equivalent rather than the same thing.
    private var material: Glass {
        player.detent == .pill ? .clear.interactive() : .regular.interactive()
    }

    /// A capsule while it is a pill, a rounded rect once it opens. The glass
    /// interpolates between the two rather than swapping them.
    private var shape: some Shape {
        RoundedRectangle(cornerRadius: player.detent == .pill ? 32 : 28, style: .continuous)
    }

    // MARK: - Panel

    @ViewBuilder
    private func panel(height: CGFloat, available: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                if player.detent > .pill {
                    Capsule()
                        .fill(.white.opacity(0.35))
                        .frame(width: 44, height: 5)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                        .accessibilityHidden(true)
                }

                header
                    .padding(.horizontal, 14)
                    .padding(.vertical, player.detent == .pill ? 0 : 4)
            }
            // The grab area, and only this. Attaching the drag to the whole
            // container meant the comments' scroll view won every swipe in the
            // full size — and the handle, being inside that container, had no
            // gesture of its own at all.
            .contentShape(.rect)
            .gesture(dragGesture(available: available))

            if player.detent > .pill, let seed = player.seed {
                statsRow(seed)
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
            }

            if player.detent == .full, let seed = player.seed {
                Divider().padding(.top, 14)
                detail(seed)
                composer(for: seed)
            }

            // Only the open sizes push their content to the top. As a pill the
            // header *is* the whole content, so a trailing spacer just left
            // dead space under the text and threw it off centre.
            if player.detent > .pill { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Artwork, title, play, close. Identical at every size — the thing that
    /// makes this feel like one container rather than three is that this row
    /// never moves.
    private var header: some View {
        HStack(spacing: 12) {
            artwork
            VStack(alignment: .leading, spacing: 2) {
                Text(track?.title ?? "Nothing playing")
                    .font(player.detent == .pill
                          ? .subheadline.weight(.semibold)
                          : .title3.weight(.bold))
                    .lineLimit(1)
                Text(subtitle)
                    .font(player.detent == .pill ? .caption : .subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)

            if let track, track.previewURL != nil {
                TrackPlayButton(track: track, seed: player.seed, size: 22)
            }

            Button {
                if player.seed != nil, player.detent > .pill {
                    player.closeSeed(isPlaying: model.player.isPlaying)
                } else {
                    model.player.stop()
                    player.dismiss()
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(player.seed != nil ? "Close seed" : "Stop playback")
        }
        .contentShape(.rect)
        .onTapGesture {
            // The pill is the way in; above it the header is a drag handle, not
            // a second control.
            guard player.detent == .pill else { return }
            if player.seed != nil {
                player.tapped()
            } else if let seed = model.player.nowPlayingSeed {
                // Played from a row rather than opened from the map — the seed
                // is known, it just was not what started the interaction.
                player.open(seed)
            }
        }
    }

    private var artwork: some View {
        ArtworkView(url: track?.artworkURL,
                    size: player.detent == .pill ? 40 : 64,
                    cornerRadius: player.detent == .pill ? 8 : 12)
    }

    private var subtitle: String {
        guard let track else { return "" }
        if player.detent == .pill, player.seed == nil {
            return "\(track.artistName) · preview"
        }
        return track.artistName
    }

    // MARK: - Stats

    /// The four numbers that decide whether a seed is worth walking to.
    private func statsRow(_ seed: Seed) -> some View {
        HStack(spacing: 10) {
            StatChip(symbol: "basket.fill", value: "\(seed.pickUpCount)", label: "pickups")
            StatChip(symbol: "heart.fill", value: "\(seed.likeCount)", label: "likes")
            StatChip(symbol: "hourglass", value: seed.timeRemaining.expiryCompact, label: "left")
            if let here = model.location.currentCoordinate {
                StatChip(symbol: "figure.walk",
                         value: seed.distance(from: here).walkLabel, label: "away")
            }
        }
    }

    // MARK: - Full detail

    @ViewBuilder
    private func detail(_ seed: Seed) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let message = seed.message, !message.isEmpty {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "quote.opening")
                            .font(.caption)
                            .foregroundStyle(Meadow.accent)
                        Text(message)
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Meadow.onGlass,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Meadow.onGlassEdge, lineWidth: 1))
                }

                actions(seed)
                planter(seed)
                commentSection(seed)
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func actions(_ seed: Seed) -> some View {
        HStack(spacing: 10) {
            Button {
                Task {
                    await model.toggleLike(seed)
                    player.update {
                        $0.isLikedByMe.toggle()
                        $0.likeCount = max(0, $0.likeCount + ($0.isLikedByMe ? 1 : -1))
                    }
                }
            } label: {
                Label("\(seed.likeCount)", systemImage: seed.isLikedByMe ? "heart.fill" : "heart")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.glass)
            .tint(seed.isLikedByMe ? .pink : nil)

            CollectButton(reach: model.reach(to: seed), prominence: .compact) {
                await collect(seed)
            }

            if let url = seed.track.externalURL {
                Link(destination: url) {
                    Image(systemName: "arrow.up.right.square")
                }
                .buttonStyle(.glass)
                .accessibilityLabel("Open in Music")
            }
        }
    }

    private func collect(_ seed: Seed) async {
        guard await model.collect(seed) == .collected else { return }
        player.update { $0.isCollectedByMe = true; $0.pickUpCount += 1 }
    }

    @ViewBuilder
    private func planter(_ seed: Seed) -> some View {
        HStack(spacing: 4) {
            Button { openProfile = ProfileRoute(id: seed.planterID) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Planted \(seed.createdAt.relativeShort)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                        if let place = seed.placeName {
                            Text(place).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            // Beside the row rather than inside it: a menu in a button's
            // label loses its taps to the button.
            if let planterProfile, planterProfile.id == seed.planterID {
                ModerationMenu(subject: .seed(seed.id), author: planterProfile.actor,
                               onHidden: { player.dismiss() })
            }
        }
        .padding(10)
        .background(Meadow.onGlass,
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Meadow.onGlassEdge, lineWidth: 1))
    }

    @ViewBuilder
    private func commentSection(_ seed: Seed) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Comments").font(.headline)

            if comments.isEmpty {
                Text("No comments yet — say something nice.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(comments) { comment in
                    HStack(alignment: .top, spacing: 10) {
                        CommentAvatarView(comment: comment, size: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(comment.authorDisplayName) · \(comment.createdAt.relativeShort)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(comment.text).font(.subheadline)
                        }
                        Spacer(minLength: 0)
                        ModerationMenu(subject: .comment(comment.id), author: comment.author,
                                       onHidden: { comments.removeAll { $0.authorID == comment.authorID } })
                    }
                }
            }
        }
    }

    /// Pinned under the scroll view rather than inside it. Replying is the
    /// reason the panel is open at this size — having to scroll to reach the
    /// field would be the same mistake the modal sheet made.
    private func composer(for seed: Seed) -> some View {
        HStack(spacing: 8) {
            TextField("Add a comment", text: $draft, axis: .vertical)
                .lineLimit(1...3)
                .focused($writing)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Meadow.onGlass, in: Capsule())
                .overlay(Capsule().strokeBorder(Meadow.onGlassEdge, lineWidth: 1))
            Button {
                Task { await send(to: seed) }
            } label: {
                if isSending { ProgressView().controlSize(.small) }
                else { Image(systemName: "arrow.up").font(.subheadline.weight(.bold)) }
            }
            .buttonStyle(.glassProminent)
            .disabled(isSending || draft.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .padding(.bottom, 14)
    }

    // MARK: - Drag

    private func dragGesture(available: CGFloat) -> some Gesture {
        // `.global`, not the default `.local`. The panel is anchored to the
        // bottom, so growing it moves its top edge — and the grab area with it,
        // right out from under the finger. Measured locally, that movement gets
        // folded back into the next translation, which is a feedback loop and
        // reads as a shake. Screen space cannot move.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                // Up is negative, and up grows the panel.
                drag = value.translation.height * -1
            }
            .onEnded { value in
                let ended = restingHeight(available) + drag

                // Velocity decides as much as position: a firm flick should
                // land where it was thrown, not where the finger stopped.
                let velocity = value.predictedEndTranslation.height - value.translation.height
                let target: SeedPlayer.Detent

                if velocity < -60 {
                    // Dragging up always opens what there is to open.
                    if player.detent == .card {
                        target = .full
                    } else if let seed = openableSeed {
                        player.open(seed)
                        target = .card
                    } else {
                        target = .pill
                    }
                } else if velocity > 60 {
                    target = step(down: player.detent)
                } else {
                    target = nearest(to: ended, available: available)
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

    private func step(down current: SeedPlayer.Detent) -> SeedPlayer.Detent {
        switch current {
        case .full: return .card
        case .card: return model.player.nowPlaying != nil ? .pill : .hidden
        default:    return .hidden
        }
    }

    private func nearest(to height: CGFloat, available: CGFloat) -> SeedPlayer.Detent {
        var candidates: [SeedPlayer.Detent] = []
        if model.player.nowPlaying != nil { candidates.append(.pill) }
        if openableSeed != nil { candidates += [.card, .full] }
        guard !candidates.isEmpty else { return .hidden }
        return candidates.min {
            abs(($0.height ?? maxHeight(available)) - height)
                < abs(($1.height ?? maxHeight(available)) - height)
        } ?? .card
    }

    private func commit(_ target: SeedPlayer.Detent) {
        // A card with no seed would render a header and four missing numbers.
        if target > .pill, player.seed == nil, let seed = openableSeed {
            player.open(seed)
        }
        if target == .hidden {
            model.player.stop()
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
        planterProfile = try? await model.backend.profile(seed.planterID)
    }

    private func send(to seed: Seed) async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isSending = true
        defer { isSending = false }
        do {
            let comment = try await model.backend.addComment(text, to: seed.id)
            comments.append(comment)
            player.update { $0.commentCount += 1 }
            draft = ""
            writing = false
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }
}
