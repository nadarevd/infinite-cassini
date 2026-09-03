import SwiftUI

/// Your own profile: identity, cosmetics, Meadow+ status, recent seeds,
/// and the doors to Edit Profile / Settings.
struct MyProfileView: View {
    @Environment(AppModel.self) private var model

    @State private var showEdit = false
    @State private var showPaywall = false
    @State private var selectedSeed: Seed?
    @State private var followList: FollowListRoute?

    var body: some View {
        NavigationStack {
            ScrollView {
                if let me = model.me {
                    VStack(spacing: 0) {
                        ProfileHeaderView(
                            profile: me,
                            onFollowers: { followList = .init(direction: .followers, userID: me.id) },
                            onFollowing: { followList = .init(direction: .following, userID: me.id) }) {
                            Button {
                                showEdit = true
                            } label: {
                                Label("Edit", systemImage: "pencil")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(.glass)
                        }

                        VStack(spacing: 16) {
                            if !model.settings.isPremium {
                                premiumCard
                            }

                            if !model.plantedSeeds.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Your recent seeds")
                                        .font(.headline)
                                    ForEach(model.plantedSeeds.prefix(5)) { seed in
                                        Button {
                                            selectedSeed = seed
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
            .sheet(item: $selectedSeed) { seed in
                SeedDetailSheet(seed: seed)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private var premiumCard: some View {
        Button {
            showPaywall = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.title2)
                    .foregroundStyle(Color(red: 0.95, green: 0.78, blue: 0.30))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Meadow+")
                        .font(.headline)
                    Text("Unlimited drops, 30-day seeds, exclusive cosmetics")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .background(
                LinearGradient(colors: [Color(red: 0.13, green: 0.25, blue: 0.18), Color(red: 0.09, green: 0.12, blue: 0.10)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color(red: 0.95, green: 0.78, blue: 0.30).opacity(0.4), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
