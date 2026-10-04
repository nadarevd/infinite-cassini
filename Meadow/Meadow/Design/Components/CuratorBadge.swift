import SwiftUI

/// Marks Meadow's own accounts and the seeds they plant, the way a verified
/// seal does: the Meadow glyph in a solid disc, next to the name or on the
/// marker.
///
/// It is information, not decoration. A curated seed has to read as Meadow's
/// at a glance, so nobody mistakes the team's picks for a stranger's. Neutral
/// (ink on paper) rather than the accent, which already means "yours" and
/// "sprout" on the map, and rather than the Meadow+ green.
struct CuratorBadge: View {
    var size: CGFloat = 18
    /// The disc. `.primary` follows the appearance; the always-dark player
    /// passes white.
    var fill: Color = .primary
    var glyph: Color = Color(.systemBackground)

    var body: some View {
        Image("MeadowGlyph")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(glyph)
            .padding(size * 0.22)
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .accessibilityElement()
            .accessibilityLabel("Curated by Meadow")
    }
}

#Preview {
    HStack(spacing: 12) {
        CuratorBadge()
        CuratorBadge(size: 24)
        CuratorBadge(fill: .white, glyph: .black).padding(6).background(.black)
    }
    .padding()
}
