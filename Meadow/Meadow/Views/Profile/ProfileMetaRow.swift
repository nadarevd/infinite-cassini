import SwiftUI

/// One fact in the profile header's quiet line: an icon and a short label,
/// and for the website, where tapping it goes.
struct ProfileMetaItem: Equatable, Identifiable {
    var symbol: String
    var text: String
    var link: URL?

    var id: String { symbol }

    /// Join date, then the place they named, then their website. Empty ones
    /// are left out rather than drawn as blanks.
    static func items(for profile: UserProfile, locale: Locale = .current) -> [ProfileMetaItem] {
        let joined = profile.joinedAt.formatted(.dateTime.month(.abbreviated).year().locale(locale))
        var items = [ProfileMetaItem(symbol: "calendar", text: "Joined \(joined)")]
        if let location = profile.location.flatMap(ProfileLinks.location) {
            items.append(ProfileMetaItem(symbol: "mappin.and.ellipse", text: location))
        }
        if let website = ProfileLinks.openableWebsite(profile.website) {
            items.append(ProfileMetaItem(symbol: "link", text: ProfileLinks.displayHost(website), link: website))
        }
        return items
    }
}

/// Joined, location and website side by side under the bio, the way X and
/// Threads lay them out. Wraps to a second line when a long place name or
/// host does not fit, and truncates only a value wider than the whole line.
struct ProfileMetaRow: View {
    var profile: UserProfile

    var body: some View {
        FlowLayout(spacing: Meadow.Space.m, lineSpacing: Meadow.Space.xs) {
            ForEach(ProfileMetaItem.items(for: profile)) { item in
                if let link = item.link {
                    Link(destination: link) { label(item) }
                        .foregroundStyle(Color.accentColor)
                        .accessibilityLabel("Website, \(item.text)")
                } else {
                    label(item)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.caption)
    }

    private func label(_ item: ProfileMetaItem) -> some View {
        HStack(spacing: Meadow.Space.xs) {
            Image(systemName: item.symbol)
                .imageScale(.small)
                .accessibilityHidden(true)
            Text(verbatim: item.text)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}
