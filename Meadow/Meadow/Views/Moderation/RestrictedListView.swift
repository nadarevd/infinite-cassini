import SwiftUI

/// Everybody you have blocked, or everybody you have muted.
///
/// Both lists exist because both actions are otherwise irreversible in
/// practice: once somebody is gone from your feed you cannot reach their
/// profile to undo it. A block with no way back is a block people are afraid
/// to use.
struct RestrictedListView: View {
    /// Muted rather than blocked. One screen, because the two differ only in
    /// their copy and which table they read.
    var muted: Bool

    @Environment(AppModel.self) private var model
    @State private var people: [UserProfile] = []
    @State private var isLoading = true

    var body: some View {
        List {
            if isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .listRowBackground(Color.clear)
            } else if people.isEmpty {
                Section {
                    Text(muted ? "You haven't muted anyone."
                               : "You haven't blocked anyone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Section {
                    ForEach(people) { person in
                        HStack(spacing: 12) {
                            AvatarView(profile: person, size: 40)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(person.displayName)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(person.handleFormatted)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            Button(muted ? "Unmute" : "Unblock") {
                                Task { await restore(person) }
                            }
                            .font(.subheadline.weight(.semibold))
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                        }
                        .padding(.vertical, 2)
                    }
                } footer: {
                    Text(muted
                         ? "Muted people can still see your posts and follow you. They aren't told."
                         : "You and a blocked person can't see each other anywhere in Meadow.")
                }
            }
        }
        .navigationTitle(muted ? "Muted accounts" : "Blocked accounts")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        defer { isLoading = false }
        guard let fetched = try? await model.backend.restrictedUsers(muted: muted) else { return }
        people = fetched
    }

    private func restore(_ person: UserProfile) async {
        do {
            if muted {
                try await model.backend.setMuted(false, userID: person.id)
            } else {
                try await model.backend.setBlocked(false, userID: person.id)
            }
            withAnimation { people.removeAll { $0.id == person.id } }
            // Their seeds are allowed back on the map.
            await model.refreshNearby(force: true)
            model.toasts.show(muted ? "Unmuted \(person.handleFormatted)"
                                    : "Unblocked \(person.handleFormatted)",
                              symbol: "person.crop.circle.badge.checkmark")
        } catch {
            model.toasts.error("That didn't go through. Try again.")
        }
    }
}
