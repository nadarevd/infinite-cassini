import SwiftUI

/// A Figma point size that follows Dynamic Type.
///
/// The design names exact sizes (18 semibold, 15 regular) that are not text
/// styles, and `.system(size:)` never scales. This keeps the size exact at the
/// default setting and scales it with the text style it sits closest to, under
/// whatever cap the screen sets with `.dynamicTypeSize(...)`.
private struct ScaledFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight

    init(size: CGFloat, weight: Font.Weight, relativeTo style: Font.TextStyle) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight))
    }
}

extension View {
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular,
                    relativeTo style: Font.TextStyle = .body) -> some View {
        modifier(ScaledFont(size: size, weight: weight, relativeTo: style))
    }
}
