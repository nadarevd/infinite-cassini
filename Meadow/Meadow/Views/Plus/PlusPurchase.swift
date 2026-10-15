import SwiftUI
import StoreKit

/// One purchase or restore in flight, for any Meadow+ surface: the busy
/// state, the outcome and the alert, so each sheet only lays itself out.
@MainActor
@Observable
final class PlusPurchase {
    private(set) var isBusy = false
    var failure: String?

    /// True when the person is now a member (paid or trial).
    func buy(_ plan: SubscriptionStore.Plan, model: AppModel) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            if case .subscribed = try await model.purchasePlus(plan) { return true }
        } catch {
            failure = error.localizedDescription
        }
        return false
    }

    func restore(model: AppModel) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            if try await model.restorePlus() {
                model.toasts.show("Meadow+ restored", symbol: "checkmark.seal.fill")
                return true
            }
            failure = "No Meadow+ subscription was found on this Apple Account."
        } catch {
            failure = error.localizedDescription
        }
        return false
    }
}

extension View {
    func plusPurchaseAlert(_ purchase: PlusPurchase) -> some View {
        alert("Couldn't complete that", isPresented: .init(
            get: { purchase.failure != nil }, set: { if !$0 { purchase.failure = nil } })) {
            Button("OK") { purchase.failure = nil }
        } message: {
            Text(purchase.failure ?? "")
        }
    }
}

/// The green primary button. Gold never fills a button (00 Identity).
struct PlusPrimaryButton: View {
    var title: String
    var isBusy = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isBusy { ProgressView().tint(Meadow.onAccent) }
                Text(title).font(.headline)
            }
            .foregroundStyle(Meadow.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 16)
            .background(Meadow.accent, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .disabled(isBusy)
    }
}

/// A quiet text button under the primary one ("Not now", "See everything").
struct PlusQuietButton: View {
    var title: String
    var tint: Color = Meadow.link
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Restore, Terms of Use and Privacy: on every surface that sells (3.1.2).
struct PlusLegalLinks: View {
    var purchase: PlusPurchase
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ViewThatFits {
            HStack(spacing: 20) { links }
            VStack(spacing: 8) { links }
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Meadow.link)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var links: some View {
        Button("Restore Purchases") {
            Task { if await purchase.restore(model: model) { dismiss() } }
        }
        .disabled(purchase.isBusy)
        Link("Terms of Use", destination: MeadowPlusContract.termsURL)
        Link("Privacy", destination: MeadowPlusContract.privacyURL)
    }
}

/// The hero's meadow (552:1531): two hills, sprouts, and your own seeds as
/// markers. Drawn, not an image, so it holds at every width and in both
/// appearances.
struct PlusHeroField: View {
    /// Up to four covers, largest marker first.
    var artwork: [URL?]
    var skin: MarkerSkin
    var shape: MarkerShape

    /// The Figma's marker placements, as fractions of the 402 × 236 hero.
    private static let markers: [(x: CGFloat, y: CGFloat, scale: CGFloat)] = [
        (0.488, 0.347, 0.95), (0.239, 0.492, 0.70), (0.746, 0.525, 0.62), (0.075, 0.644, 0.50),
    ]
    private static let sprouts: [(x: CGFloat, y: CGFloat, scale: CGFloat)] = [
        (0.373, 0.788, 1), (0.652, 0.763, 0.8), (0.876, 0.703, 1),
        (0.129, 0.847, 0.8), (0.294, 0.873, 0.7), (0.746, 0.839, 0.9),
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                Meadow.Quest.hero
                Hill.back.fill(Meadow.Pollen.hillBack)
                Hill.front.fill(Meadow.Pollen.hillFront)
                ForEach(Self.markers.indices, id: \.self) { index in
                    let spot = Self.markers[index]
                    MarkerView(skin: skin, shape: shape, state: MarkerState(), isSelected: false) {
                        ArtworkView(url: artwork.indices.contains(index) ? artwork[index] : nil,
                                    size: MarkerGeometry.artworkRect(shape).width, cornerRadius: 0)
                    }
                    .scaleEffect(spot.scale, anchor: .topLeading)
                    .offset(x: w * spot.x, y: h * spot.y)
                }
                ForEach(Self.sprouts.indices, id: \.self) { index in
                    let spot = Self.sprouts[index]
                    Sprout()
                        .frame(width: 16 * spot.scale, height: 18 * spot.scale)
                        .offset(x: w * spot.x, y: h * spot.y)
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    /// The Figma's two hill paths (402 × 236), scaled to the hero.
    private struct Hill: Shape {
        /// Start y, then two cubic segments: (c1, c2, end) each.
        var start: CGFloat
        var curves: [(CGPoint, CGPoint, CGPoint)]

        static let back = Hill(start: 150, curves: [
            (CGPoint(x: 80, y: 112), CGPoint(x: 170, y: 118), CGPoint(x: 240, y: 140)),
            (CGPoint(x: 300, y: 158), CGPoint(x: 350, y: 150), CGPoint(x: 402, y: 128)),
        ])
        static let front = Hill(start: 196, curves: [
            (CGPoint(x: 90, y: 166), CGPoint(x: 190, y: 170), CGPoint(x: 280, y: 186)),
            (CGPoint(x: 330, y: 195), CGPoint(x: 370, y: 192), CGPoint(x: 402, y: 184)),
        ])

        func path(in rect: CGRect) -> Path {
            let sx = rect.width / 402, sy = rect.height / 236
            func p(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x * sx, y: point.y * sy) }
            var path = Path()
            path.move(to: CGPoint(x: 0, y: start * sy))
            for (c1, c2, end) in curves { path.addCurve(to: p(end), control1: p(c1), control2: p(c2)) }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: 0, y: rect.maxY))
            path.closeSubpath()
            return path
        }
    }

    /// The Figma sprout: a stem and two leaves (16 × 18).
    private struct Sprout: View {
        var body: some View {
            Canvas { context, size in
                let sx = size.width / 16, sy = size.height / 18
                func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * sx, y: y * sy) }
                var stem = Path(); stem.move(to: p(8, 18)); stem.addLine(to: p(8, 8))
                context.stroke(stem, with: .color(Color(red: 0.286, green: 0.769, blue: 0.427)),
                               style: StrokeStyle(lineWidth: 1.6 * sx, lineCap: .round))
                var left = Path(); left.move(to: p(8, 10))
                left.addCurve(to: p(0.5, 5), control1: p(6, 5), control2: p(3, 4))
                left.addCurve(to: p(8, 10), control1: p(2, 9), control2: p(5, 10.5))
                context.fill(left, with: .color(Color(red: 0.431, green: 0.910, blue: 0.569)))
                var right = Path(); right.move(to: p(8, 9))
                right.addCurve(to: p(15.5, 4), control1: p(10, 4), control2: p(13, 3))
                right.addCurve(to: p(8, 9), control1: p(14, 8), control2: p(11, 9.5))
                context.fill(right, with: .color(Color(red: 0.659, green: 0.969, blue: 0.745)))
            }
        }
    }
}
