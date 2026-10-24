import SwiftUI

/// Your own profile: identity, cosmetics, Meadow+ status, the activity tabs,
/// and the doors to Edit Profile / Settings.
struct MyProfileView: View {
    @Environment(AppModel.self) private var model

    @State private var showEdit = false
    @State private var followList: FollowListRoute?
    /// Bumped on pull-to-refresh, so the activity lanes reload with everything
    /// else rather than staying on whatever they fetched when you arrived.
    @State private var reloadToken = 0
    /// Status bar plus navigation bar: where the profile tabs pin.
    @State private var topInset: CGFloat = 0
    /// See `ProfileHeaderView.onCollapsedChange`.
    @State private var isCollapsed = false
    @State private var postCount: Int?
    @State private var isSearching = false
    @State private var showQuests = false
    /// The first profile fetch failed (offline at launch), so the screen offers
    /// a retry instead of a spinner that nothing will ever stop.
    @State private var profileLoadFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                if let me = model.me {
                    VStack(spacing: 0) {
                        // Below the bars, floating over the banner (zero height).
                        ToastSlot(top: topInset + 4, bottom: 8).padding(.horizontal, 16)
                        ProfileHeaderView(
                            profile: me,
                            onFollowers: { followList = .init(direction: .followers, userID: me.id) },
                            onFollowing: { followList = .init(direction: .following, userID: me.id) },
                            badge: profileBadge,
                            levelRow: levelRow,
                            collapseLine: topInset,
                            onCollapsedChange: { isCollapsed = $0 }) {
                            EmptyView()
                        }

                        profileActions
                        ProfileActivityView(userID: me.id, reloadToken: reloadToken,
                                        pinnedTop: topInset)
                    }
                } else if profileLoadFailed {
                    ContentUnavailableView {
                        Label("Couldn't load your profile", systemImage: "person.crop.circle.badge.exclamationmark")
                    } description: {
                        Text("Check your connection and try again.")
                    } actions: {
                        Button("Try Again") {
                            Task {
                                profileLoadFailed = false
                                await model.reloadProfile()
                                profileLoadFailed = model.me == nil
                            }
                        }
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
            }
            .ignoresSafeArea(edges: .top)
            // Without this the toolbar dims the top of the banner photo.
            .scrollEdgeEffectHidden(true, for: .top)
            // A new account's profile is shorter than the screen, and a scroll
            // view with nothing to scroll never offers the pull.
            .scrollBounceBehavior(.always)
            .profileCompactBar(profile: model.me, postCount: postCount,
                               isCollapsed: isCollapsed, height: topInset) {
                isSearching = true
            }
            #if DEBUG
            .navigationDestination(isPresented: .constant(AppModel.debugScreen?.hasPrefix("settings") == true
                                                     || AppModel.debugScreen?.hasPrefix("zone") == true)) { SettingsView() }
            #endif
            .navigationDestination(item: $followList) { route in
                FollowListView(direction: route.direction, userID: route.userID)
            }
            .navigationDestination(isPresented: $isSearching) {
                FeedSearchView(author: model.me?.asActor)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityIdentifier("profile.settings")
                }
            }
            .refreshable {
                reloadToken += 1
                await model.reloadProfile()
                if model.me != nil { profileLoadFailed = false }
                await loadPostCount()
                await model.loadGarden()
            }
            .task {
                #if DEBUG
                if Autopilot.scene == .editProfile { showEdit = true }
                #endif
                await model.reloadProfile()
                profileLoadFailed = model.me == nil && !Task.isCancelled
                await loadPostCount()
                await model.loadGarden(maxAge: 60)
                if model.quests.board == nil { model.refreshQuests() }
                // An existing beta member's first look at their badge.
                await model.refreshPlus()
                model.celebrateFoundingIfFirstView()
            }
            // Your own posts change from anywhere (the tab bar's composer, a
            // post's menu), and the header's count follows without a reload.
            .onReceive(NotificationCenter.default.publisher(for: .meadowPostDidChange)) { note in
                if let change = PostChange.from(note), let id = model.me?.id, let count = postCount {
                    postCount = max(0, count + change.postCountDelta(for: id))
                }
            }
            .sheet(isPresented: $showEdit) {
                EditProfileSheet()
            }
            .sheet(isPresented: $showQuests) {
                QuestsView()
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Meadow.Quest.sheet)
                    .presentationContentInteraction(.resizes)
                    .presentationDragIndicator(.visible)
            }
                    }
    }

    /// Your level, above the stats so it reads as identity. Only once the
    /// server grants XP: an older server has no levels to show.
    private var levelRow: AnyView? {
        guard let board = model.quests.board, board.grantsRewards else { return nil }
        // Free, or badges hidden: your rank is yours alone (Figma 551:20212),
        // so it says so instead of riding beside your name.
        if model.plus != nil,
           let tier = NameBadgeRules.privateRank(tier: board.progress.badge, publicBadge: model.plus?.badge()) {
            return AnyView(PrivateRankLine(tier: tier, level: board.progress.level.level) { showQuests = true })
        }
        return AnyView(ProfileLevelRow(progress: board.progress) { showQuests = true })
    }

    /// Nothing to offer during the beta, so the name stands on its own.
    private var profileBadge: AnyView? {
        guard BetaMode.sellsSubscription, !model.isPremium else { return nil }
        return AnyView(upsellPill)
    }

    /// The tier, offered once and quietly.
    private var upsellPill: some View {
        MeadowUpsell(style: .pill,
                     // Beside the display name the verb is redundant — the pill
                     // is obviously a button, and "Get" made it wider than the
                     // name it sits next to.
                     title: "Meadow+",
                     message: "Unlimited seeds that last 30 days.",
                     actionLabel: "Get Meadow+") {
            model.presentPaywall(.browsing)
        }
    }

    /// Two equal actions, the way profiles present them everywhere. Stats takes
    /// the slot Share Profile has on X, because on your *own* profile the thing
    /// you came back for is your numbers.
    private var profileActions: some View {
        HStack(spacing: 12) {
            NavigationLink { StatsView().onAppear { model.analytics.log(.statsOpened) } } label: {
                Text("Your Stats").frame(maxWidth: .infinity)
            }
            .buttonStyle(.profileAction)

            Button { showEdit = true } label: {
                Text("Edit Profile").frame(maxWidth: .infinity)
            }
            .buttonStyle(.profileAction)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
    }

    private func loadPostCount() async {
        guard let id = model.me?.id else { return }
        postCount = try? await model.backend.postCount(of: id)
    }
}

/// "[badge] Bloom · Level 23 · Only you see this": your rank on your own
/// profile while your name shows no badges to anybody else.
struct PrivateRankLine: View {
    var tier: RankTier
    var level: Int
    var open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 6) {
                QuestRankBadge(tier: tier, size: 20)
                Text("\(tier.title) · Level \(level)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Text("· Only you see this")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tier.title) badge, level \(level). Only you see this.")
        .accessibilityHint("Opens Quests")
    }
}
