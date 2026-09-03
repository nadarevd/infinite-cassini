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
                NavigationLink {
                    PublicProfileView(userID: profile.id)
                } label: {
                    row(profile)
                }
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

    private func row(_ profile: UserProfile) -> some View {
        HStack(spacing: 12) {
            AvatarView(profile: profile, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(profile.displayName)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if profile.isPremium {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundStyle(Color(red: 0.95, green: 0.78, blue: 0.30))
                    }
                }
                Text(profile.handleFormatted)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !profile.bio.isEmpty {
                    Text(profile.bio)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
        .padding(.vertical, 4)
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
