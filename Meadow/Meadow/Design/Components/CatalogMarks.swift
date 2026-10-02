import SwiftUI

/// App-icon marks for the two catalogs, drawn rather than shipped as assets so
/// they stay sharp at any size and need nothing dropped into the catalog.
///
/// Sized like an app icon on purpose: people choose between these the way they
/// choose between apps, by recognising the tile before reading the name.
enum CatalogMark {
    @ViewBuilder
    static func view(for kind: MusicProviderKind, size: CGFloat = 60) -> some View {
        switch kind {
        case .appleMusic: AppleMusicMark(size: size)
        default:          PreviewCatalogMark(size: size)
        }
    }

    /// The iOS icon corner, as a fraction of the side.
    static func corner(_ size: CGFloat) -> CGFloat { size * 0.225 }
}

/// A pink-red tile with a white note.
///
/// TODO: Before release, swap this for Apple's official Apple Music artwork
/// from the Apple Music identity guidelines. This is a stand-in drawn to the
/// same proportions; Apple's marketing terms require the supplied artwork,
/// unmodified, wherever the service is named with a logo.
struct AppleMusicMark: View {
    var size: CGFloat = 60

    var body: some View {
        RoundedRectangle(cornerRadius: CatalogMark.corner(size), style: .continuous)
            .fill(LinearGradient(
                colors: [Color(red: 0.984, green: 0.361, blue: 0.455),
                         Color(red: 0.980, green: 0.137, blue: 0.231)],
                startPoint: .top, endPoint: .bottom))
            .overlay {
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.5, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A white waveform on Meadow green: the preview catalog is Meadow's own
/// default, so it wears Meadow's colour rather than a borrowed brand.
struct PreviewCatalogMark: View {
    var size: CGFloat = 60

    /// Bar heights as fractions of the tile, from the design's 10/22/32/18/8.
    private static let bars: [CGFloat] = [10, 22, 32, 18, 8].map { $0 / 60 }

    var body: some View {
        RoundedRectangle(cornerRadius: CatalogMark.corner(size), style: .continuous)
            .fill(LinearGradient(colors: [Meadow.accent, Meadow.heroGreen],
                                 startPoint: .top, endPoint: .bottom))
            .overlay {
                HStack(spacing: size * 0.067) {
                    ForEach(Self.bars.indices, id: \.self) { index in
                        Capsule()
                            .fill(.white)
                            .frame(width: size * 0.067, height: size * Self.bars[index])
                    }
                }
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

#Preview("Catalog marks") {
    HStack(spacing: 16) {
        AppleMusicMark()
        PreviewCatalogMark()
    }
    .padding()
}
