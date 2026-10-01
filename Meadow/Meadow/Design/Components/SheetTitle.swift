import SwiftUI

/// A navigation bar title with an optional subtitle led by a small accent icon.
///
/// For the `.principal` toolbar slot, where `navigationSubtitle` cannot carry
/// an icon. Living in the real navigation bar, rather than in a hand-built
/// header, is what keeps a push from this screen free of a layout jump: the
/// bar is already there, so the next screen's content does not have to settle
/// under one that arrives mid-transition.
struct SheetTitle: View {
    var title: String
    var subtitle: String?
    var subtitleSymbol: String = "location.fill"

    var body: some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.headline)
            if let subtitle {
                HStack(spacing: 3) {
                    Image(systemName: subtitleSymbol)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Meadow.accent)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
