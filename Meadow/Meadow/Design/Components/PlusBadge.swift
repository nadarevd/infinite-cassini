import SwiftUI

/// The Meadow+ badge (Figma `Meadow+/Badge`, 550:62): the pollen rosette with
/// the sprout-plus, or the Founding trophy. Two drawings per kind, as in the
/// component: the large one for 96 pt and up, the name-row one (drawn for
/// 16 to 20 pt) for names, rows and anything up to 32 pt, where the large
/// art's laurels and scallops turn to mush.
struct PlusBadge: View {
    var kind: PlusBadgeKind
    var size: CGFloat = 16

    var body: some View {
        Image(Self.asset(kind, size: size))
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel(kind == .founding ? "Founding Meadow Plus member" : "Meadow Plus member")
    }

    static func asset(_ kind: PlusBadgeKind, size: CGFloat) -> String {
        let small = size <= 32
        switch kind {
        case .plus: return small ? "PlusBadge/MeadowPlusBadgeSmall" : "PlusBadge/MeadowPlusBadge"
        case .founding: return small ? "PlusBadge/FoundingBadgeSmall" : "PlusBadge/FoundingBadge"
        }
    }
}

/// The lockup with the gold "+" (Figma `Meadow+/Wordmark`, 551:13), for the
/// paywall and the Meadow+ settings header only.
struct PlusWordmark: View {
    var height: CGFloat = 24

    var body: some View {
        Image("PlusBadge/MeadowPlusWordmark")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel("Meadow Plus")
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack { PlusBadge(kind: .plus, size: 96); PlusBadge(kind: .founding, size: 96) }
        HStack { PlusBadge(kind: .plus); PlusBadge(kind: .founding) }
        PlusWordmark()
    }
}
