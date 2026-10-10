import SwiftUI

/// Your own profile: identity, cosmetics, Meadow+ status, the activity tabs,
/// and the doors to Edit Profile / Settings.
struct MyProfileView: View {
    @Environment(AppModel.self) private var model

    @State private var showEdit = false
    @State private var showPaywall = false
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

    var body: some View {
        NavigationStack {
            ScrollView {
                if let me = model.me {
                    VStack(spacing: 0) {
                        // In the content, not over it: the banner runs under
                        // the bars, so a slot along the edge sat on the photo,
                        // avatar and name. Here it pushes them down.
                        ToastSlot(top: topInset + 4, bottom: 8).padding(.horizontal, 16)
                        ProfileHeaderView(
                            profile: withQuestBadge(me),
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
                                                     || AppModel.debugScreen == "zone")) { SettingsView() }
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
                }
            }
            .refreshable {
                reloadToken += 1
                await model.reloadProfile()
                await loadPostCount()
                await model.loadGarden()
            }
            .task {
                #if DEBUG
                if Autopilot.scene == .editProfile { showEdit = true }
                #endif
                await model.reloadProfile()
                await loadPostCount()
                await model.loadGarden(maxAge: 60)
                if model.quests.board == nil { model.refreshQuests() }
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
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
                    }
    }

    /// Your level, above the stats so it reads as identity. Only once the
    /// server grants XP: an older server has no levels to show.
    private var levelRow: AnyView? {
        guard let board = model.quests.board, board.grantsRewards else { return nil }
        return AnyView(ProfileLevelRow(progress: board.progress) { showQuests = true })
    }

    /// The board is fresher than the profile fetch: a tier earned a moment
    /// ago shows beside your name straight away.
    private func withQuestBadge(_ profile: UserProfile) -> UserProfile {
        guard let board = model.quests.board, board.grantsRewards else { return profile }
        let progress = board.progress
        var profile = profile
        profile.questLevel = progress.level.level
        profile.questBadge = progress.showBadge ? progress.badge : nil
        return profile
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
                     message: "Unlimited drops and longer-lived seeds.",
                     actionLabel: "Get Meadow+") {
            showPaywall = true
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
