import SwiftUI

/// Your own profile: identity, cosmetics, Meadow+ status, recent seeds,
/// and the doors to Edit Profile / Settings.
struct MyProfileView: View {
    @Environment(AppModel.self) private var model

    @State private var showEdit = false
    @State private var showPaywall = false
    @State private var followList: FollowListRoute?
    /// Bumped on pull-to-refresh, so the activity lanes reload with everything
    /// else rather than staying on whatever they fetched when you arrived.
    @State private var reloadToken = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                if let me = model.me {
                    VStack(spacing: 0) {
                        ProfileHeaderView(
                            profile: me,
                            onFollowers: { followList = .init(direction: .followers, userID: me.id) },
                            onFollowing: { followList = .init(direction: .following, userID: me.id) },
                            badge: profileBadge) {
                            EmptyView()
                        }

                        profileActions
                        ProfileActivityView(userID: me.id, reloadToken: reloadToken)

                        VStack(spacing: 16) {

                            if !model.plantedSeeds.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Your recent seeds")
                                        .font(.headline)
                                    ForEach(model.plantedSeeds.prefix(5)) { seed in
                                        Button {
                                            model.open(seed)
                                        } label: {
                                            SeedRowView(seed: seed)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(16)
                    }
                } else {
                    ProgressView()
                        .padding(.top, 80)
                }
            }
            .ignoresSafeArea(edges: .top)
            // Without this the toolbar dims the top of the banner photo.
            .scrollEdgeEffectHidden(true, for: .top)
            // A new account's profile is shorter than the screen, and a scroll
            // view with nothing to scroll never offers the pull.
            .scrollBounceBehavior(.always)
            .navigationDestination(item: $followList) { route in
                FollowListView(direction: route.direction, userID: route.userID)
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
                await model.loadGarden()
            }
            .task {
                await model.reloadProfile()
                await model.loadGarden()
            }
            .sheet(isPresented: $showEdit) {
                EditProfileSheet()
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
                    }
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
}
