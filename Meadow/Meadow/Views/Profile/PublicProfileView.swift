import SwiftUI

/// Another planter's public profile: banner, bio, follow, recent seeds.
struct PublicProfileView: View {
    var userID: UUID

    @Environment(AppModel.self) private var model
    @State private var profile: UserProfile?
    @State private var recentSeeds: [Seed] = []
    @State private var selectedSeed: Seed?

    var body: some View {
        ScrollView {
            if let profile {
                VStack(spacing: 0) {
                    ProfileHeaderView(profile: profile) {
                        followButton(profile)
                    }

                    VStack(spacing: 16) {
                        HStack(spacing: 10) {
                            StatChip(symbol: "leaf.fill", value: "\(profile.seedsPlanted)", label: "planted")
                            StatChip(symbol: "basket.fill", value: "\(profile.seedsCollected)", label: "collected")
                            StatChip(symbol: "person.2.fill", value: "\(profile.followerCount)", label: "followers")
                            StatChip(symbol: "person.badge.plus", value: "\(profile.followingCount)", label: "following")
                        }

                        if !recentSeeds.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Recent seeds")
                                    .font(.headline)
                                ForEach(recentSeeds) { seed in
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
        .task {
            profile = try? await model.backend.profile(userID)
            recentSeeds = (try? await model.backend.recentSeeds(by: userID, limit: 5)) ?? []
        }
        .sheet(item: $selectedSeed) { seed in
            SeedDetailSheet(seed: seed)
                .presentationDetents([.medium, .large])
        }
    }

    @ViewBuilder
    private func followButton(_ profile: UserProfile) -> some View {
        let button = Button {
            Task {
                let newValue = !profile.isFollowedByMe
                await model.setFollowing(newValue, userID: profile.id)
                self.profile?.isFollowedByMe = newValue
                self.profile?.followerCount += newValue ? 1 : -1
            }
        } label: {
            Label(profile.isFollowedByMe ? "Following" : "Follow",
                  systemImage: profile.isFollowedByMe ? "checkmark" : "plus")
                .font(.subheadline.weight(.semibold))
        }

        if profile.isFollowedByMe {
            button.buttonStyle(.glass)
        } else {
            button.buttonStyle(.glassProminent)
        }
    }
}

/// Shared banner + avatar + identity block, used by both profile screens.
struct ProfileHeaderView<Accessory: View>: View {
    var profile: UserProfile
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                profile.bannerStyle.gradient
                    .frame(height: 160)

                HStack(alignment: .bottom) {
                    AvatarView(profile: profile, size: 84)
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 4))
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
                    if profile.isPremium {
                        Image(systemName: "sparkles")
                            .font(.caption)
                            .foregroundStyle(Color(red: 0.95, green: 0.78, blue: 0.30))
                    }
                }
                Text(profile.handleFormatted)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !profile.bio.isEmpty {
                    Text(profile.bio)
                        .font(.callout)
                        .padding(.top, 2)
                }
                Text("Wandering since \(profile.joinedAt.formatted(.dateTime.month(.wide).year()))")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 48)
        }
    }
}
