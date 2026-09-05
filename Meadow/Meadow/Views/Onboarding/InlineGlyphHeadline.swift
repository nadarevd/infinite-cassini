import SwiftUI

/// A headline with the Meadow glyph and one accented word set inline, matching
/// the tour copy in the design ("Plant ♪ seeds around the world.").
///
/// Built as stacked rows rather than one wrapping paragraph: the design breaks
/// after the glyph group every time, and an explicit break is more reliable
/// than hoping a flow layout wraps in the same place at every text size.
struct InlineGlyphHeadline: View {
    var leading: String
    var accented: String
    var trailing: String
    var size: CGFloat = 32
    /// The colour of the plain words. The accented one keeps its green, which
    /// carries on paper and against the night side of the globe alike.
    var tint: Color = Meadow.ink

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                Text(leading)
                    .foregroundStyle(tint)
                Image("MeadowGlyph")
                    .resizable()
                    .scaledToFit()
                    .frame(height: size * 0.94)
                    .foregroundStyle(Meadow.accent)
                Text(accented)
                    .foregroundStyle(Meadow.accent)
            }
            Text(trailing)
                .foregroundStyle(tint)
        }
        .font(.system(size: size, weight: .semibold))
        .tracking(Meadow.tracking(forSize: size))
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(leading) \(accented) \(trailing)")
    }
}
