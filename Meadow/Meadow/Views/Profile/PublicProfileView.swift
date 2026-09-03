import SwiftUI

/// Another planter's public profile: banner, bio, follow, recent seeds.
struct PublicProfileView: View {
    var userID: UUID

    @Environment(AppModel.self) private var model
    @State private var profile: UserProfile?
    @State private var recentSeeds: [Seed] = []
    @State private var selectedSeed: Seed?
    @State private var followList: FollowListRoute?

    var body: some View {
        ScrollView {
            if let profile {
                VStack(spacing: 0) {
                    ProfileHeaderView(
                        profile: profile,
                        onFollowers: { followList = .init(direction: .followers, userID: profile.id) },
                        onFollowing: { followList = .init(direction: .following, userID: profile.id) }) {
                        followButton(profile)
                    }

                    VStack(spacing: 16) {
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
        .scrollEdgeEffectHidden(true, for: .top)
        .navigationDestination(item: $followList) { route in
            FollowListView(direction: route.direction, userID: route.userID)
        }
        .refreshable {
            profile = try? await model.backend.profile(userID)
            recentSeeds = (try? await model.backend.recentSeeds(by: userID, limit: 5)) ?? []
        }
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
    @ViewBuilder var accessory: () -> Accessory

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
                    if profile.isPremium { MemberBadge() }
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

                ProfileStatsRow(profile: profile,
                                onFollowers: onFollowers,
                                onFollowing: onFollowing)
                    .padding(.top, 8)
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
            stat(profile.seedsPlanted, "Planted")
            stat(profile.seedsCollected, "Collected")
            Button(action: onFollowers) { stat(profile.followerCount, "Followers") }
                .buttonStyle(.plain)
            Button(action: onFollowing) { stat(profile.followingCount, "Following") }
                .buttonStyle(.plain)
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(value.compactCount)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.primary)
            Text(label)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }
}


/// The "+" that marks a Meadow+ member, sitting next to their display name the
/// way a verification badge would.
struct MemberBadge: View {
    var size: CGFloat = 18

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: size * 0.6, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.meadowGreen, in: Circle())
            .accessibilityLabel("Meadow Plus member")
    }
}
