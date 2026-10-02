import SwiftUI

/// Followers / following, paged in as you scroll. Rows push through to the
/// full public profile.
struct FollowListView: View {
    let direction: FollowDirection
    let userID: UUID

    @Environment(AppModel.self) private var model

    @State private var profiles: [UserProfile] = []
    @State private var isLoading = false
    @State private var reachedEnd = false
    @State private var failure: String?

    private static let pageSize = 20

    var body: some View {
        List {
            ForEach(profiles) { profile in
                ZStack {
                    // The link sits behind the row so the follow button on top
                    // of it stays tappable; a button inside a NavigationLink
                    // label never receives the tap.
                    NavigationLink { PublicProfileView(userID: profile.id) } label: { EmptyView() }
                        .opacity(0)
                    row(profile)
                }
                .listRowInsets(.init(top: 6, leading: 16, bottom: 6, trailing: 16))
                .alignmentGuide(.listRowSeparatorLeading) { _ in 72 }
            }

            if let failure {
                retryRow(failure)
            } else if !reachedEnd {
                // Appearing on screen is what triggers the next page.
                loadingRow
                    .onAppear { Task { await loadNextPage() } }
            }
        }
        .listStyle(.plain)
        .navigationTitle(direction.title)
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if profiles.isEmpty, reachedEnd, failure == nil {
                EmptyStateView(
                    symbol: direction == .followers ? "person.2" : "person.badge.plus",
                    title: direction == .followers ? "No followers yet" : "Not following anyone yet",
                    message: direction == .followers
                        ? "Plant seeds people love and they'll show up here."
                        : "Collect a seed and follow the planter to start building a feed.")
            }
        }
    }

    /// Name and bio in full ink, handle muted — the split every social app uses,
    /// because the name and what they say about themselves are the two things
    /// you are actually reading down the list for.
    private func row(_ profile: UserProfile) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarView(profile: profile, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(profile.displayName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if profile.isPremium, BetaMode.showsPaidFeatures {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(Meadow.plus)
                    }
                }

                HStack(spacing: 6) {
                    Text(profile.handleFormatted)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if profile.followsYou {
                        Text("Follows you")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                }

                if !profile.bio.isEmpty {
                    Text(profile.bio)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .padding(.top, 2)
                }
            }
            // Claims the row rather than sharing it with a `Spacer`. Two
            // flexible children in an HStack split the width evenly, which was
            // squeezing every handle into an ellipsis for no reason.
            .frame(maxWidth: .infinity, alignment: .leading)

            followButton(profile)
        }
        .padding(.vertical, 6)
    }

    /// Following state, settable from the list. Filled when you don't follow
    /// them, outlined when you do — the same reading as the profile screen, so
    /// the button means one thing everywhere.
    @ViewBuilder
    private func followButton(_ profile: UserProfile) -> some View {
        if profile.id == model.me?.id {
            EmptyView()
        } else {
            let following = profile.isFollowedByMe
            Button {
                Task { await setFollowing(!following, on: profile.id) }
            } label: {
                Text(following ? "Following" : "Follow")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(following ? Color.primary : Color(.systemBackground))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(following ? AnyShapeStyle(.clear) : AnyShapeStyle(Color.primary),
                                in: Capsule())
                    .overlay(Capsule().strokeBorder(following ? Color(.separator) : .clear,
                                                    lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(following ? "Following \(profile.displayName)"
                                          : "Follow \(profile.displayName)")
        }
    }

    private func setFollowing(_ following: Bool, on id: UUID) async {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        let before = profiles[index]
        profiles[index].isFollowedByMe = following
        profiles[index].followerCount = max(0, before.followerCount + (following ? 1 : -1))
        if await !model.setFollowing(following, userID: id),
           let index = profiles.firstIndex(where: { $0.id == id }) {
            profiles[index] = before
        }
    }

    private var loadingRow: some View {
        HStack {
            Spacer()
            ProgressView()
                .padding(.vertical, 12)
            Spacer()
        }
        .listRowSeparator(.hidden)
    }

    private func retryRow(_ message: String) -> some View {
        VStack(spacing: 8) {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Try again") {
                failure = nil
                Task { await loadNextPage() }
            }
            .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .listRowSeparator(.hidden)
    }

    private func loadNextPage() async {
        guard !isLoading, !reachedEnd else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let page = try await model.backend.follows(direction, userID: userID,
                                                       limit: Self.pageSize, offset: profiles.count)
            // A short page means the server has nothing left to give.
            if page.count < Self.pageSize { reachedEnd = true }

            // Guard against a page overlapping what's already on screen.
            let known = Set(profiles.map(\.id))
            profiles.append(contentsOf: page.filter { !known.contains($0.id) })
        } catch {
            failure = error.localizedDescription
        }
    }
}
