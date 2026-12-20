import SwiftUI

/// Another planter's public profile: banner, bio, follow, and their tabs.
struct PublicProfileView: View {
    var userID: UUID

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    /// Present only inside a sheet; see `EnvironmentValues.openFullProfile`.
    @Environment(\.openFullProfile) private var openFullProfile
    /// Where the profile's top is on screen, which in a sheet is the sheet's
    /// top: how far up it has been dragged (`ProfileScroll.translucency`).
    @State private var sheetTop: CGFloat = 0
    @State private var profile: UserProfile?
    /// Set when the profile could not be fetched, so the screen offers a
    /// retry rather than a spinner that never ends.
    @State private var loadFailed = false
    @State private var followList: FollowListRoute?
    /// Bumped by pull-to-refresh, since the lanes sit inside this scroll view
    /// and cannot own the gesture themselves.
    @State private var reloadToken = 0
    /// Status bar plus navigation bar: where the profile tabs pin.
    @State private var topInset: CGFloat = 0
    /// Whether the name has scrolled under the bars. A boolean, not the
    /// name's position: see `ProfileHeaderView.onCollapsedChange`.
    @State private var isCollapsed = false
    @State private var postCount: Int?
    @State private var isSearching = false
    /// Somebody you blocked: their bio, avatar and links stay hidden until
    /// you unblock them, the same as their posts and seeds.
    @State private var isBlocked = false

    var body: some View {
        ScrollView {
            if isBlocked, let profile {
                ContentUnavailableView {
                    Label("You blocked \(profile.handleFormatted)", systemImage: "hand.raised")
                } description: {
                    Text("You won't see each other's posts, seeds or profiles.")
                } actions: {
                    Button("Unblock") {
                        Task {
                            do {
                                try await model.backend.setBlocked(false, userID: profile.id)
                                isBlocked = false
                                await model.refreshNearby(force: true)
                            } catch {
                                model.toasts.error("That didn't go through. Try again.")
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.top, 80)
            } else if let profile {
                VStack(spacing: 0) {
                    ProfileHeaderView(
                        profile: profile,
                        onFollowers: { followList = .init(direction: .followers, userID: profile.id) },
                        onFollowing: { followList = .init(direction: .following, userID: profile.id) },
                        collapseLine: topInset,
                        onCollapsedChange: { isCollapsed = $0 }) {
                        // One height for all three (`ProfileHeaderButton.height`),
                        // one glass, full-strength icons: dimmed circles beside
                        // the Follow capsule read as disabled.
                        HStack(spacing: 8) {
                            followButton(profile)
                            if let openFullProfile {
                                // Out of the sheet and onto a page of its own,
                                // as from the Feed. Only in a sheet: on a page
                                // there is nowhere further to go.
                                Button {
                                    openFullProfile(profile.id)
                                } label: {
                                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .frame(width: ProfileHeaderButton.height,
                                               height: ProfileHeaderButton.height)
                                        .contentShape(.circle)
                                        .glassEffect(.regular.interactive(), in: .circle)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Open full profile")
                            }
                            // Reporting an account, not one of its posts: the
                            // pattern people look for is on the profile, and a
                            // profile is its own reportable thing.
                            ModerationMenu(
                                subject: .profile(profile.id),
                                author: ActivityActor(id: profile.id,
                                                      displayName: profile.displayName,
                                                      handle: profile.handle,
                                                      avatarURL: profile.avatarURL),
                                onHidden: { dismiss() },
                                appearance: .glassCircle,
                                hitSize: ProfileHeaderButton.height)
                        }
                    }

                    // The same lanes as your own profile, minus Likes. Before
                    // this, another planter's profile ended at their seeds —
                    // so a post you had just read in the feed was unreachable
                    // from the person who wrote it.
                    ProfileActivityView(userID: userID, reloadToken: reloadToken,
                                        pinnedTop: topInset,
                                        translucency: ProfileScroll.translucency(
                                            sheetTop: sheetTop, isInSheet: openFullProfile != nil))
                }
            } else if loadFailed {
                ContentUnavailableView {
                    Label("Couldn't load this profile", systemImage: "person.crop.circle.badge.exclamationmark")
                } description: {
                    Text("Check your connection and try again.")
                } actions: {
                    Button("Try Again") { Task { await load() } }
                        .buttonStyle(.bordered)
                }
                .padding(.top, 80)
            } else {
                ProgressView()
                    .padding(.top, 80)
            }
        }
        .coordinateSpace(.named(ProfileScroll.space))
        // Measured, not read from `safeAreaInsets`, which is zero here
        // because the banner runs under the bars. A sheet starts below the
        // status bar, so only whatever part of it the profile overlaps counts.
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { minY in
            topInset = ProfileScroll.pinnedTop(scrollViewMinY: minY)
            sheetTop = minY
        }
        .ignoresSafeArea(edges: .top)
        .scrollEdgeEffectHidden(true, for: .top)
        // A profile with three seeds on it is shorter than the screen, and a
        // scroll view with nothing to scroll never offers the pull — which is
        // what made refresh look broken on exactly the profiles you'd want to
        // refresh.
        .scrollBounceBehavior(.always)
        .profileCompactBar(profile: profile, postCount: postCount,
                           isCollapsed: isCollapsed, height: topInset) {
            isSearching = true
        }
        .navigationDestination(item: $followList) { route in
            FollowListView(direction: route.direction, userID: route.userID)
        }
        .navigationDestination(isPresented: $isSearching) {
            FeedSearchView(author: profile?.asActor)
        }
        .refreshable {
            await load()
            reloadToken &+= 1
        }
        .task { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
            if let change = PostChange.from(note), let count = postCount {
                postCount = max(0, count + change.postCountDelta(for: userID))
            }
        }
            }

    /// Keeps what is on screen when a refresh fails; only a first load that
    /// fails turns into the error state.
    private func load() async {
        loadFailed = false
        do {
            profile = try await model.backend.profile(userID)
            isBlocked = (try? await model.backend.moderationState(for: userID))?.isBlocked ?? false
        } catch is CancellationError {
            return
        } catch {
            loadFailed = profile == nil
            return
        }
        postCount = try? await model.backend.postCount(of: userID)
    }

    /// Glass drawn here rather than by `.glass` / `.glassProminent`, which
    /// size the capsule from their own padding: the circles beside it could
    /// not match that height. Same looks: clear glass when following, the
    /// accent-tinted glass when not.
    private func followButton(_ profile: UserProfile) -> some View {
        let following = profile.isFollowedByMe
        return Button {
            Task {
                let newValue = !profile.isFollowedByMe
                guard await model.setFollowing(newValue, userID: profile.id) else { return }
                self.profile?.isFollowedByMe = newValue
                self.profile?.followerCount += newValue ? 1 : -1
            }
        } label: {
            Label(following ? "Following" : "Follow", systemImage: following ? "checkmark" : "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(following ? Color.primary : Color.white)
                .padding(.horizontal, 16)
                .frame(height: ProfileHeaderButton.height)
                .contentShape(.capsule)
                .glassEffect(following ? .regular.interactive()
                                       : .regular.tint(Color.accentColor).interactive(),
                             in: .capsule)
        }
        .buttonStyle(.plain)
    }
}

/// The profile header's row of glass buttons: Follow, open full profile,
/// "…". One height, so the circles' diameter is the capsule's, and 44 so
/// each is a full tap target.
enum ProfileHeaderButton {
    static let height: CGFloat = 44
}

/// Identifies which follow list a profile screen is pushing to.
struct FollowListRoute: Identifiable, Hashable {
    var direction: FollowDirection
    var userID: UUID
    var id: String { "\(direction)-\(userID)" }
}

/// Shared banner + avatar + identity block, used by both profile screens.
struct ProfileHeaderView<Accessory: View>: View {
    var profile: UserProfile
    var onFollowers: () -> Void = {}
    var onFollowing: () -> Void = {}
    /// Rides beside the display name. It sat on its own line under the handle
    /// before, which put seven stacked elements above the fold — name, handle,
    /// offer, song, join date, counts, buttons — and made the offer look like
    /// part of the person's identity rather than a badge on it.
    var badge: AnyView?
    /// Your own level row ("Level 23 ━━ Bloom ›"), under the handle. Others'
    /// profiles have none: their level follows the handle instead, and
    /// their progress is theirs.
    var levelRow: AnyView?
    /// The line in the profile's scroll view the name row has to pass under
    /// before the screen collapses into its compact bar: the top inset.
    var collapseLine: CGFloat = 0
    /// Told only when the name crosses `collapseLine`, never the raw position.
    /// It used to report the row's `maxY` on every frame of a scroll, and the
    /// profile kept that in `@State`, so every frame re-evaluated the whole
    /// page (header, pager, lanes) to learn a boolean that flips at most
    /// twice per scroll.
    var onCollapsedChange: (Bool) -> Void = { _ in }
    @ViewBuilder var accessory: () -> Accessory
    @Environment(AppModel.self) private var model

    @ViewBuilder
    private var banner: some View {
        if let photo = ProfileMediaFiles.resolve(profile.bannerURL) {
            AsyncImage(url: photo) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Theme.profilePlaceholder
            }
        } else {
            Theme.profilePlaceholder
        }
    }

    @Namespace private var photoZoom
    @State private var isViewingAvatar = false

    /// Tapping the photo opens it large, the way every native profile does.
    /// Only here, never in the feed: a feed avatar is a way to the profile,
    /// and a photo viewer would get in front of that. The placeholder mark is
    /// not a photo, so it stays a plain image with nothing to tap.
    @ViewBuilder
    private var avatar: some View {
        let ringed = AvatarView(profile: profile, size: 84)
            .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 4))
        if let photo = ProfileMediaFiles.resolve(profile.avatarURL) {
            Button { isViewingAvatar = true } label: { ringed }
                .buttonStyle(.plain)
                .matchedTransitionSource(id: "avatar", in: photoZoom)
                .accessibilityLabel("\(profile.displayName)'s profile photo")
                .accessibilityHint("Opens the photo larger")
                .fullScreenCover(isPresented: $isViewingAvatar) {
                    ProfilePhotoViewer(url: photo, name: profile.displayName)
                        .navigationTransition(.zoom(sourceID: "avatar", in: photoZoom))
                }
        } else {
            ringed
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                // Height derives from width at a fixed 2:1, matching the crop
                // window, so an uploaded banner lands exactly as it was framed.
                Color.clear
                    .aspectRatio(Theme.bannerAspectRatio, contentMode: .fit)
                    .overlay { banner }
                    .clipped()

                HStack(alignment: .bottom) {
                    avatar
                        .offset(y: 40)
                    Spacer()
                    accessory()
                        .padding(.bottom, 10)
                }
                .padding(.horizontal, 16)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(profile.displayName)
                        .font(.title3.bold())
                        .lineLimit(1)
                    UserBadges(profile)
                    if let badge { badge }
                    Spacer(minLength: 0)
                }
                // Compared inside the geometry closure, so the action (and the
                // state write behind it) only runs when the answer flips:
                // `onGeometryChange` skips values equal to the last one.
                .onGeometryChange(for: Bool.self) {
                    $0.frame(in: .named(ProfileScroll.space)).maxY < collapseLine
                } action: { onCollapsedChange($0) }
                Text(levelRow == nil ? profile.questLevel.map { "\(profile.handleFormatted) · Level \($0)" } ?? profile.handleFormatted
                                     : profile.handleFormatted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let levelRow { levelRow.padding(.top, 6) }
                if !profile.bio.isEmpty {
                    Text(profile.bio)
                        .font(.callout)
                        .padding(.top, 2)
                }

                ProfileMetaRow(profile: profile)
                    .padding(.top, 8)

                ProfileStatsRow(profile: profile,
                                onFollowers: onFollowers,
                                onFollowing: onFollowing)
                    .padding(.top, 8)
                if let song = RepeatSong(owner: profile) {
                    HStack {
                        FavoriteTrackChip(song: song)
                        Spacer(minLength: 0)
                    }
                    .padding(.top, 10)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 48)
        }
    }
}


/// Inline counts in the style X uses on profiles: bold number, muted label,
/// followers/following tappable through to the full list.
struct ProfileStatsRow: View {
    var profile: UserProfile
    var onFollowers: () -> Void
    var onFollowing: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            // Down for planted, up for collected. Spelled out, these two ate
            // the row and left "Followers" and "Following" truncated to
            // "Follow…" — and unlike those, they are not tappable, so they can
            // afford to be the terse pair.
            stat(profile.seedsPlanted,
                 detail: Image(systemName: "arrow.down"),
                 spoken: "planted")
            stat(profile.seedsCollected,
                 detail: Image(systemName: "arrow.up"),
                 spoken: "collected")
            Button(action: onFollowers) {
                stat(profile.followerCount, detail: Text("Followers"), spoken: "followers")
            }
            .buttonStyle(.plain)
            Button(action: onFollowing) {
                stat(profile.followingCount, detail: Text("Following"), spoken: "following")
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }

    private func stat(_ value: Int, detail: some View, spoken: String) -> some View {
        HStack(spacing: 4) {
            Text(value.compactCount)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.primary)
            detail
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value) \(spoken)")
    }
}


/// The song somebody pinned to their profile, chosen at signup.
///
/// Small and quiet — it sits under the bio rather than competing with it — but
/// playable, because a profile that tells you what someone sounds like and then
/// won't play it is a worse profile than one that says nothing.
///
/// Played through the now-playing bar, which shows it like a seed's song so it
/// can be paused or stopped from anywhere, and opens into the same card.
struct FavoriteTrackChip: View {
    var song: RepeatSong

    @Environment(AppModel.self) private var model

    private var track: MusicTrack { song.track }

    private var isPlaying: Bool {
        model.player.isCurrent(track) && model.player.isPlaying
    }

    var body: some View {
        Button {
            guard track.previewURL != nil else { return }
            model.player.toggle(track, repeatSong: song)
            // Also when resuming the same song, which the bar's own
            // track-change hook in RootView does not see.
            model.seedPlayer.showPill()
        } label: {
            HStack(spacing: 9) {
                ArtworkView(url: track.artworkURL, size: 26, cornerRadius: 6)

                // One line, title then artist, each capped so the pill stays
                // short however long the names run.
                HStack(spacing: 5) {
                    Text(Self.clipped(track.title, to: 22))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("·")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Text(Self.clipped(track.artistName, to: 18))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)

                if track.previewURL != nil {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Meadow.accent)
                        .contentTransition(.symbolEffect(.replace))
                        .padding(.trailing, 2)
                }
            }
            .padding(6)
            .padding(.trailing, 6)
            .background(Color(.secondarySystemBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(track.previewURL == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("On repeat: \(track.title) by \(track.artistName)")
        .accessibilityAddTraits(track.previewURL == nil ? [] : .isButton)
    }

    /// Cut by characters, not points, so a short name never leaves a gap and
    /// a long one never stretches the pill.
    private static func clipped(_ text: String, to limit: Int) -> String {
        text.count > limit
            ? text.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…"
            : text
    }
}


/// A profile photo, large, on black. Zooms out of the avatar it was tapped
/// from and back into it; a tap anywhere or a swipe down puts it away, as in
/// Photos and Contacts, so there is no close button to find.
struct ProfilePhotoViewer: View {
    var url: URL
    var name: String
    @Environment(\.dismiss) private var dismiss
    @State private var drag: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) - 32
            ZStack {
                Color.black.opacity(1 - min(abs(drag) / 400, 0.6)).ignoresSafeArea()
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ProgressView().tint(.white)
                }
                .frame(width: side, height: side)
                .clipShape(Circle())
                .offset(y: drag)
                .scaleEffect(1 - min(abs(drag) / 1500, 0.2))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .contentShape(Rectangle())
        .onTapGesture { dismiss() }
        .gesture(
            DragGesture()
                .onChanged { drag = max($0.translation.height, -60) }
                .onEnded { value in
                    if value.translation.height > 120 || value.predictedEndTranslation.height > 300 {
                        dismiss()
                    } else {
                        withAnimation(.spring(duration: 0.3)) { drag = 0 }
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name)'s profile photo")
        .accessibilityAddTraits(.isImage)
        .accessibilityAction(.escape) { dismiss() }
        .accessibilityAction(named: "Close") { dismiss() }
        .statusBarHidden()
    }
}
