import SwiftUI

/// The "Tinted pill" setting: a still wash of the cover's colours behind the
/// pill's content.
///
/// Still on purpose (see docs/feasibility/lava-lamp-pill.md): the pill is on
/// screen for as long as music plays, across every tab, so the card's moving
/// lava lamp there would cost battery all day and move colour under a 15pt
/// title and three buttons. This changes only when the song does, with a
/// crossfade (none under Reduce Motion).
///
/// The system owns the accessory's glass; this is drawn inside the content we
/// supply, clipped to the capsule, under the text. With no cover, or before
/// its colours are known, it draws nothing and the pill is the normal one.
struct PillTintBackground: View {
    var url: URL?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil while there is nothing to tint with. Kept across a song change
    /// until the next cover's colours are known, as the cover itself is.
    @State private var palette: ArtworkPalette?

    init(url: URL?) {
        self.url = url
        // The palette the card already worked out paints on the first frame;
        // the accessory rebuilds its content when touched.
        _palette = State(initialValue: Self.usable(url.flatMap { ArtworkPaletteStore.shared.cached($0) }))
    }

    /// The fallback greens mean "no cover", which is the plain pill.
    private static func usable(_ palette: ArtworkPalette?) -> ArtworkPalette? {
        palette == .fallback ? nil : palette
    }

    private var tint: PillTint? {
        guard let palette else { return nil }
        let colors = palette.colors.map { color -> PillTint.RGB in
            let resolved = color.resolve(in: environment)
            return PillTint.RGB(Double(resolved.red), Double(resolved.green), Double(resolved.blue))
        }
        return PillTint(colors: colors, isDark: scheme == .dark)
    }

    var body: some View {
        ZStack {
            if let tint {
                LinearGradient(colors: tint.stops.map { Color(.sRGB, red: $0.r, green: $0.g, blue: $0.b) },
                               startPoint: .leading, endPoint: .trailing)
                    .opacity(tint.opacity)
                    // One view per tint, so a song change crossfades the two
                    // rather than relying on gradient interpolation.
                    .id(tint)
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: tint)
        // The glass clips it to its own shape; this only keeps the corners
        // round if a placement ever does not.
        .clipShape(.capsule)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: url) {
            guard let url else { palette = nil; return }
            let found = await ArtworkPaletteStore.shared.palette(for: url)
            guard !Task.isCancelled else { return }
            palette = Self.usable(found)
        }
    }
}

/// The colours and strength of the pill's wash, chosen so the pill's own
/// text stays legible. Pure, so `PillTintTests` checks it against the worst
/// covers in both appearances.
///
/// The pill's text is the system's primary label: black on light glass, white
/// on dark. The wash is laid over an estimate of that glass at the highest
/// strength where every colour in it still gives the text `minimumContrast`
/// (WCAG's 7:1, so the secondary artist line and the glyphs keep a margin).
/// A pale cover in dark mode or a black one in light mode therefore tints
/// faintly, and a cover that agrees with the appearance tints fully.
struct PillTint: Hashable {
    struct RGB: Hashable {
        var r, g, b: Double
        init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }
    }

    /// Leading to trailing: the cover's strongest colours, at most three.
    let stops: [RGB]
    let opacity: Double

    /// How far the wash reaches past the pill's content, so it meets the
    /// accessory's glass, which clips it. The slot's inset is about 6pt.
    static let glassBleed: CGFloat = 10

    static let maximumOpacity = 0.42
    static let minimumOpacity = 0.08
    static let minimumContrast = 7.0

    /// Roughly what the accessory's glass shows behind the content; the
    /// real glass also lets the page through, which only a phone shows.
    static func glass(isDark: Bool) -> RGB { isDark ? RGB(0.11, 0.11, 0.12) : RGB(0.95, 0.95, 0.96) }

    /// Nil when there are no colours, or none survive at any strength worth
    /// drawing: the plain pill, rather than a wash nobody can see.
    init?(colors: [RGB], isDark: Bool) {
        let stops = Array(colors.prefix(3))
        guard !stops.isEmpty else { return nil }
        let base = Self.glass(isDark: isDark)
        let text = isDark ? 1.0 : 0.0
        var opacity = Self.maximumOpacity
        while opacity >= Self.minimumOpacity {
            let worst = stops.map { Self.contrast(Self.luminance(Self.over(base, $0, opacity)), text) }.min() ?? 0
            if worst >= Self.minimumContrast {
                self.stops = stops.count == 1 ? [stops[0], stops[0]] : stops
                self.opacity = opacity
                return
            }
            opacity -= 0.02
        }
        return nil
    }

    /// `top` at `opacity` over `base`, in gamma-encoded sRGB as SwiftUI
    /// blends by default.
    static func over(_ base: RGB, _ top: RGB, _ opacity: Double) -> RGB {
        RGB(base.r + (top.r - base.r) * opacity,
            base.g + (top.g - base.g) * opacity,
            base.b + (top.b - base.b) * opacity)
    }

    /// WCAG relative luminance.
    static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double {
            let v = min(max(v, 0), 1)
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    static func contrast(_ a: Double, _ b: Double) -> Double {
        (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
