import SwiftUI

/// Figma `Production / Explore buttons` (769:38404): the map's button glyphs.
///
/// Each glyph is a 120-unit master split into layers, all on the same 120 x
/// 120 canvas so they stack without offsets. Ink layers are template SVGs
/// tinted with `Meadow.ink`, so they flip with light and dark like the SF
/// Symbols they replace; leaf layers keep their own gradient. Both are vector
/// (Preserve Vector Data), so they stay crisp at any scale.
///
/// The box is 24 pt in a 40 pt circle (the Figma export size) and scales with
/// `.title3`, the text style the SF Symbols used, so Dynamic Type grows them
/// the same way up to the bar's `.xxLarge` cap.
struct ExploreGlyph: View {
    enum Layer {
        case ink(String)
        case art(String)
    }

    var layers: [Layer]
    /// Ink colour; white on the Apple Music button.
    var ink: Color = Meadow.ink

    /// Points at the default text size; 24 is the Figma export size.
    var base: CGFloat = 24

    @ScaledMetric(relativeTo: .title3) private var scale: CGFloat = 1
    private var size: CGFloat { base * scale }

    var body: some View {
        ZStack {
            ForEach(layers.indices, id: \.self) { index in
                switch layers[index] {
                case .ink(let name):
                    Image(name).resizable().foregroundStyle(ink)
                case .art(let name):
                    // The Figma leaf's drop shadow (y 1.5, blur 1.5 on 120),
                    // which the asset catalog's SVG renderer does not draw.
                    Image(name).resizable()
                        .shadow(color: Color(red: 0.03, green: 0.25, blue: 0.1).opacity(0.3),
                                radius: size / 120 * 1.5, y: size / 120 * 1.5)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

extension ExploreGlyph {
    static let mapTools = ExploreGlyph(layers: [.ink("ExploreMapToolsInk"), .art("ExploreMapToolsLeaf")])
    static let quests = ExploreGlyph(layers: [.ink("ExploreQuestsInk"), .art("ExploreQuestsLeaf")])
    static let autoCollect = ExploreGlyph(layers: [.ink("ExploreCollectInk"), .art("ExploreCollectLeaf")])
    static let locate = ExploreGlyph(layers: [.ink("ExploreLocateInk"), .art("ExploreLocateLeaf")])
    /// `location.fill` drawn as the leaf, on regular glass.
    static let following = ExploreGlyph(layers: [.art("ExploreFollowing")])
    static let inbox = ExploreGlyph(layers: [.ink("ExploreInboxInk"), .art("ExploreInboxLeaf")])
    static let seedCompass = ExploreGlyph(layers: [.ink("ExploreCompassTail"), .art("ExploreCompassLeaf"),
                                                   .ink("ExploreCompassPivot"), .art("ExploreCompassCap")])
    /// The same glyph at another base size (the compass's needle, the
    /// trophy inside its ring).
    func sized(_ base: CGFloat) -> ExploreGlyph {
        var copy = self
        copy.base = base
        return copy
    }

    static let appleMusic = ExploreGlyph(layers: [.ink("ExploreAppleMusic")], ink: .white)
}

/// Figma `Auto-collect running` option B (810:912): stop in ink inside a
/// leaf-green ring of the time left, 26 pt in the 40 pt pill.
struct CollectRunningGlyph: View {
    var startedAt: Date?
    var endsAt: Date?

    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 26

    var body: some View {
        // 1 s is plenty: the ring is 60 pt round, so even a 5 minute session
        // moves it about 0.2 pt a tick.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let unit = size / 26
            ZStack {
                Circle()
                    .stroke(Meadow.ink.opacity(0.16), lineWidth: 1.95 * unit)
                Circle()
                    .trim(from: 0, to: remaining(at: context.date))
                    .stroke(LinearGradient(colors: [Color(red: 0.455, green: 0.925, blue: 0.573),
                                                    Color(red: 0.204, green: 0.780, blue: 0.349),
                                                    Color(red: 0.102, green: 0.604, blue: 0.263)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            style: StrokeStyle(lineWidth: 1.95 * unit, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                RoundedRectangle(cornerRadius: 1.95 * unit)
                    .fill(Meadow.ink)
                    .frame(width: 7.8 * unit, height: 7.8 * unit)
            }
            .frame(width: 19.07 * unit, height: 19.07 * unit)
            .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }

    /// Time left as a fraction of the session; full for "until I stop".
    private func remaining(at date: Date) -> CGFloat {
        guard let startedAt, let endsAt, endsAt > startedAt else { return 1 }
        let fraction = endsAt.timeIntervalSince(date) / endsAt.timeIntervalSince(startedAt)
        return CGFloat(min(1, max(0, fraction)))
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack(spacing: 8) {
            ForEach(Array([ExploreGlyph.mapTools, .seedCompass, .quests, .autoCollect,
                           .locate, .following, .inbox].enumerated()), id: \.offset) { _, glyph in
                glyph.frame(width: 40, height: 40).glassEffect(.regular, in: .circle)
            }
        }
        CollectRunningGlyph(startedAt: .now.addingTimeInterval(-60), endsAt: .now.addingTimeInterval(240))
    }
    .padding()
}
