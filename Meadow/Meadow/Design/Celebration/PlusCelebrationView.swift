import SwiftUI

/// The Meadow+ subscribe moment (Figma `Meadow/Meadow+` · 04 Bloom), drawn
/// with Meadow's own art: rows of the rustle tuft grow up in depth, the
/// person's seeds sprout among them as real markers, petals and sparkles
/// drift through, and the badge rises out of the meadow with one specular
/// sweep, lands on the avatar, then on the name row.
///
/// The timeline (`PlusCelebration`) is pure; this view only draws it. It runs
/// in one `TimelineView` that pauses at the end, so nothing draws per frame
/// once the badge has landed.
struct PlusCelebrationView: View {
    var variant: PlusCelebration.Variant
    var profile: UserProfile?
    /// Seed artwork for the sprouting markers (the person's own covers).
    var artwork: [String] = ["TourArtIceman", "TourArtPinkWhite", "TourArtSeaOfCloud"]
    /// Debug and autopilot only: freeze the frame at this time, for frame sheets.
    var frozenAt: Double?
    var onDone: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var finished = false
    @State private var rising = false
    @State private var landed = false

    var body: some View {
        GeometryReader { proxy in
            TimelineView(.animation(paused: finished || frozenAt != nil)) { timeline in
                let time = frozenAt ?? (finished ? PlusCelebration.duration
                                                  : timeline.date.timeIntervalSince(start))
                if reduceMotion {
                    reduced(proxy.size, time: time)
                } else {
                    scene(proxy.size, time: time)
                }
            }
        }
        .background(Meadow.paper)
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture {
            guard frozenAt == nil, !finished,
                  PlusCelebration.skip(at: Date().timeIntervalSince(start)) != nil else { return }
            finish()
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.55), trigger: rising) { _, now in now }
        .sensoryFeedback(.success, trigger: landed) { _, now in now }
        .task {
            guard frozenAt == nil else { return }
            AccessibilityNotification.Announcement(variant.announcement).post()
            if reduceMotion {
                try? await Task.sleep(for: .seconds(PlusCelebration.reducedFade))
                landed = true
                finished = true
                return
            }
            try? await Task.sleep(for: .seconds(PlusCelebration.riseStart))
            rising = true
            try? await Task.sleep(for: .seconds(PlusCelebration.landAvatar - PlusCelebration.riseStart))
            landed = true
            try? await Task.sleep(for: .seconds(PlusCelebration.duration - PlusCelebration.landAvatar))
            finished = true
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func finish() {
        landed = true
        finished = true
    }

    // MARK: - Layout

    private struct Stage {
        var size: CGSize
        var avatar: CGPoint { CGPoint(x: size.width / 2, y: size.height * 0.26) }
        static let avatarSide: CGFloat = 96
        /// The badge's slot on the avatar: bottom right, overlapping the rim.
        var avatarBadge: CGPoint { CGPoint(x: avatar.x + 34, y: avatar.y + 34) }
        static let avatarBadgeSide: CGFloat = 30
        static let nameBadgeSide: CGFloat = 20
        /// The flight's arc bends out to the right of the name row, so the
        /// badge never passes over the name on its way to the avatar.
        var flightBow: CGPoint { CGPoint(x: size.width * 0.96, y: avatarBadge.y + 70) }
        var centre: CGPoint { CGPoint(x: size.width / 2, y: size.height * 0.52) }
        static let heroSide: CGFloat = 132
        var meadowTop: CGFloat { size.height * 0.66 }
    }

    // MARK: - Full motion

    @ViewBuilder private func scene(_ size: CGSize, time: Double) -> some View {
        let stage = Stage(size: size)
        let pose = PlusCelebration.badge(at: time)
        ZStack {
            MeadowRows(size: size, time: time, rows: 0..<3)
            seeds(stage, time: time)
            MeadowRows(size: size, time: time, rows: 3..<5)
            DriftingLight(size: size, time: time)
            card(stage, pose: pose, time: time)
            badge(stage, pose: pose)
            footer(stage, visible: PlusCelebration.progress(time, from: 1.15, to: 1.4))
        }
        .frame(width: size.width, height: size.height)
    }

    /// The person's seeds, sprouting between the middle rows: their own skin
    /// in the middle, the two particle skins either side.
    private func seeds(_ stage: Stage, time: Double) -> some View {
        let skins: [MarkerSkin] = [.cherryBlossom, profile?.markerSkin ?? .metallicGold, .sparkle]
        // Fractions of the screen, and when each sprouts.
        let spots = [CGPoint(x: 0.2, y: 0.83), CGPoint(x: 0.53, y: 0.78), CGPoint(x: 0.83, y: 0.85)]
        let delays = [0.30, 0.22, 0.36]
        return ZStack {
            ForEach(skins.indices, id: \.self) { index in
                let spot = spots[index]
                let delay = delays[index]
                let grow = PlusCelebration.backOut(PlusCelebration.progress(time, from: delay, to: delay + 0.34))
                MarkerView(skin: skins[index], shape: profile?.markerShape ?? .circle,
                           state: MarkerState(), isSelected: false) {
                    Image(artwork[index % artwork.count]).resizable().scaledToFill()
                }
                .scaleEffect(1.25 * grow, anchor: MarkerGeometry.anchorUnit)
                .opacity(min(1, grow * 3))
                .position(x: stage.size.width * spot.x,
                          y: stage.size.height * spot.y - MarkerGeometry.size.height / 2)
            }
        }
        .accessibilityHidden(true)
    }

    /// Avatar and name row: where the badge lands.
    private func card(_ stage: Stage, pose: PlusCelebration.BadgePose, time: Double) -> some View {
        let appear = PlusCelebration.easeInOut(PlusCelebration.progress(time, from: 0.75, to: 1.05))
        return VStack(spacing: 12) {
            AvatarView(profile: profile, size: Stage.avatarSide)
                .overlay(Circle().strokeBorder(Meadow.paper, lineWidth: 3))
            HStack(spacing: 6) {
                Text(profile?.displayName.nonEmpty ?? "You")
                    .font(.title3.weight(.semibold))
                Image(variant.landedAsset)
                    .resizable()
                    .frame(width: Stage.nameBadgeSide, height: Stage.nameBadgeSide)
                    .scaleEffect(pose.nameBadge)
                    .opacity(min(1, pose.nameBadge * 2))
                    .accessibilityHidden(true)
            }
        }
        .opacity(appear)
        .offset(y: (1 - appear) * 8)
        .position(x: stage.avatar.x, y: stage.avatar.y + 18)
    }

    @ViewBuilder private func badge(_ stage: Stage, pose: PlusCelebration.BadgePose) -> some View {
        let below = CGPoint(x: stage.centre.x, y: stage.size.height + Stage.heroSide)
        let risen = mix(below, stage.centre, pose.rise)
        let place = PlusCelebration.flightPoint(from: risen, bow: stage.flightBow, to: stage.avatarBadge, pose.flight)
        let side = Stage.heroSide + (Stage.avatarBadgeSide - Stage.heroSide) * pose.flight
        // The flight art hands over to the landed art in the last stretch.
        let landing = PlusCelebration.progress(pose.flight, from: 0.7, to: 1)
        let artScale = variant.flightArtScale + (1 - variant.flightArtScale) * landing
        ZStack {
            Image(variant.asset)
                .resizable()
                .overlay {
                    if let sweep = pose.sweep { SpecularSweep(progress: sweep, asset: variant.asset) }
                }
                .scaleEffect(artScale)
                .offset(y: side * variant.flightArtOffset * (1 - landing))
                .opacity(1 - landing)
            Image(variant.landedAsset)
                .resizable()
                .opacity(landing)
        }
            .frame(width: side, height: side)
            // A contact shadow only once it sits on the avatar: no glow, ever.
            .shadow(color: .black.opacity(0.18 * pose.flight), radius: 2, y: 1)
            .rotationEffect(.degrees(-8 * (1 - pose.rise)))
            .position(place)
            .opacity(pose.rise > 0 ? 1 : 0)
            .accessibilityHidden(true)
    }

    private func footer(_ stage: Stage, visible: Double) -> some View {
        VStack(spacing: 14) {
            Text(variant == .member ? "Welcome to Meadow+" : "Your Founding badge")
                .font(.title2.weight(.bold))
            Text(variant == .member ? "Plant as much as you like." : "Thank you for growing Meadow from the start.")
                .font(.subheadline)
                // Meadow's own secondary ink: `.secondary` over the paper fell
                // under 4.5:1 on dark.
                .foregroundStyle(Meadow.inkSecondary)
                .multilineTextAlignment(.center)
            Button("Continue", action: onDone)
                .buttonStyle(.borderedProminent)
                .tint(Meadow.accent)
                .controlSize(.large)
                .padding(.top, 6)
        }
        .padding(.horizontal, 32)
        .opacity(visible)
        .allowsHitTesting(visible > 0.5)
        .position(x: stage.size.width / 2, y: stage.size.height * 0.5)
    }

    // MARK: - Reduce Motion: a calm cross-fade, no particles

    private func reduced(_ size: CGSize, time: Double) -> some View {
        let stage = Stage(size: size)
        let fade = PlusCelebration.easeInOut(PlusCelebration.progress(time, from: 0, to: PlusCelebration.reducedFade))
        let end = PlusCelebration.BadgePose(rise: 1, flight: 1, sweep: nil, nameBadge: 1)
        return ZStack {
            MeadowRows(size: size, time: PlusCelebration.duration, rows: 0..<3)
            seeds(stage, time: PlusCelebration.duration)
            MeadowRows(size: size, time: PlusCelebration.duration, rows: 3..<5)
            card(stage, pose: end, time: PlusCelebration.duration)
            badge(stage, pose: end)
            footer(stage, visible: 1)
        }
        .opacity(fade)
        .frame(width: size.width, height: size.height)
    }

    private func mix(_ from: CGPoint, _ target: CGPoint, _ amount: Double) -> CGPoint {
        CGPoint(x: from.x + (target.x - from.x) * amount, y: from.y + (target.y - from.y) * amount)
    }
}

// shortcut: a gradient band, not a Metal shader; the Metal toolchain is not
// installed on the build machine. Move to `colorEffect` if it ever is.
/// One specular pass across the badge: a 25° warm band, masked by the
/// badge's own art so light falls only on metal (no glow outside it), blended
/// in `.plusLighter` so it brightens the gold rather than painting over it.
private struct SpecularSweep: View {
    var progress: Double
    var asset: String

    var body: some View {
        GeometryReader { proxy in
            let side = proxy.size.width
            LinearGradient(stops: [.init(color: .clear, location: 0),
                                   .init(color: Color(red: 1, green: 0.96, blue: 0.82).opacity(0.25), location: 0.3),
                                   .init(color: Color(red: 1, green: 0.98, blue: 0.9).opacity(0.9), location: 0.5),
                                   .init(color: Color(red: 1, green: 0.96, blue: 0.82).opacity(0.25), location: 0.7),
                                   .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: side * 0.45, height: side * 2)
                .rotationEffect(.degrees(25))
                .offset(x: side * (-0.7 + 1.4 * progress) + side * 0.275, y: -side * 0.5)
        }
        .blendMode(.plusLighter)
        .mask(Image(asset).resizable())
        .allowsHitTesting(false)
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

// MARK: - The meadow

/// Five rows of the rustle tuft on hill bands, back to front. Back
/// rows are smaller, paler and rise less (parallax); every row grows from its
/// roots with a small overshoot, then sways once and comes to rest, so the
/// last frame is the still meadow.
private struct MeadowRows: View {
    var size: CGSize
    var time: Double
    /// Which rows this layer draws: the seeds sprout between the back and the front.
    var rows: Range<Int> = 0..<5

    private struct Row {
        var ground: CGFloat
        var scale: CGFloat
        var rise: CGFloat
        var hill: Color
        var far: Bool
    }

    private var allRows: [Row] {
        let unit = size.width / 402
        return [
            Row(ground: 0.70, scale: 1.5 * unit, rise: 40, hill: IllustrationPalette.hillFar, far: true),
            Row(ground: 0.76, scale: 1.0 * unit, rise: 70, hill: IllustrationPalette.hillBack, far: false),
            Row(ground: 0.84, scale: 1.45 * unit, rise: 110, hill: IllustrationPalette.hillFront, far: false),
            Row(ground: 0.95, scale: 2.0 * unit, rise: 150, hill: IllustrationPalette.hillFront, far: false),
            Row(ground: 1.06, scale: 2.7 * unit, rise: 200, hill: IllustrationPalette.hillFront, far: false)
        ]
    }

    var body: some View {
        Canvas { context, size in
            let all = allRows
            for index in rows {
                let row = all[index]
                let grow = PlusCelebration.growth(row: index, of: all.count, at: time)
                let lift = (1 - min(1, grow)) * row.rise
                let ground = size.height * row.ground + lift
                var hill = Path()
                hill.move(to: CGPoint(x: 0, y: ground - 10))
                hill.addCurve(to: CGPoint(x: size.width, y: ground - 4),
                              control1: CGPoint(x: size.width * 0.35, y: ground - 34 + CGFloat(index) * 6),
                              control2: CGPoint(x: size.width * 0.7, y: ground + 14))
                hill.addLine(to: CGPoint(x: size.width, y: size.height + 200))
                hill.addLine(to: CGPoint(x: 0, y: size.height + 200))
                hill.closeSubpath()
                context.fill(hill, with: .color(row.hill))
                drawTufts(&context, row: row, index: index, ground: ground, grow: grow)
            }
        }
        .accessibilityHidden(true)
    }

    /// A gentle sway that fades out by the end, so the final frame is still.
    private func sway(_ phase: Double) -> Double {
        let envelope = sin(.pi * PlusCelebration.progress(time, from: 0.1, to: PlusCelebration.duration))
        return sin(time * 7 + phase) * 6 * envelope
    }

    private func drawTufts(_ context: inout GraphicsContext, row: Row, index: Int, ground: CGFloat, grow: Double) {
        let art = RustleTuftArt.self
        let canvas = row.far ? art.farCanvas.width : art.tuft.width
        let step = canvas * row.scale * (row.far ? 0.8 : 0.4)
        let count = Int(size.width / step) + 2
        for column in 0..<count {
            let seed = Double(column * 7 + index * 13)
            let look = PlusCelebration.tuft(row: index, column: column, blades: art.blades.count)
            let left = (CGFloat(column) - 0.5 + CGFloat(look.jitter)) * step
            let scale = row.scale * CGFloat(look.scale)
            var tuft = context
            tuft.translateBy(x: left, y: ground)
            tuft.rotate(by: .degrees(look.rotation * grow))
            tuft.scaleBy(x: scale * (look.mirrored ? -1 : 1), y: scale * grow)
            if row.far {
                tuft.translateBy(x: -art.farRoot.x, y: -art.farRoot.y)
                drawFar(&tuft, angle: sway(seed))
            } else {
                tuft.translateBy(x: -art.root.x, y: -art.root.y)
                drawTuft(&tuft, angle: sway(seed + Double(index)), omitting: look.omittedBlade)
            }
        }
    }

    private func drawTuft(_ context: inout GraphicsContext, angle: Double, omitting omitted: Int?) {
        let art = RustleTuftArt.self
        for (number, blade) in art.blades.enumerated() where number != omitted {
            var layer = context
            layer.translateBy(x: blade.pivotX, y: art.root.y)
            layer.rotate(by: .degrees(angle * blade.amplitude))
            layer.translateBy(x: -blade.pivotX, y: -art.root.y)
            for piece in blade.pieces { layer.fill(piece.path, with: .color(piece.color)) }
        }
        context.fill(art.rootShade, with: .color(IllustrationPalette.vein))
    }

    private func drawFar(_ context: inout GraphicsContext, angle: Double) {
        let root = RustleTuftArt.farRoot
        for blade in RustleTuftArt.farBlades {
            var layer = context
            layer.translateBy(x: root.x, y: root.y)
            layer.rotate(by: .degrees(angle))
            layer.translateBy(x: -root.x, y: -root.y)
            for piece in blade { layer.fill(piece.path, with: .color(piece.color)) }
        }
    }
}

// MARK: - Petals and sparkles

/// Cherry Blossom's petals and Sparkle's stars (the marker system's own
/// particles), drifting up and across the light while the meadow grows.
/// Pollen gold appears only as the sparkles' light. All gone by the end.
private struct DriftingLight: View {
    var size: CGSize
    var time: Double

    private static let petals = 9
    private static let sparkles = 8

    var body: some View {
        Canvas { context, size in
            let petal = context.resolve(Image("FallingPetal"))
            let star = context.resolve(Image("SparkleParticle"))
            let fadeOut = 1 - PlusCelebration.progress(time, from: 1.05, to: PlusCelebration.duration)
            for index in 0..<Self.petals {
                let born = 0.15 + Double(index) * 0.06
                let life = PlusCelebration.progress(time, from: born, to: born + 1.1)
                guard life > 0, life < 1 else { continue }
                let order = Double(index)
                let across = size.width * (0.08 + 0.84 * frac(order * 0.618))
                let spotX = across + CGFloat(sin(life * 5 + order) * 18) + CGFloat(life) * 40
                let spotY = size.height * (0.92 - 0.38 * life) - CGFloat(frac(order * 0.37) * 60)
                var layer = context
                layer.opacity = sin(.pi * life) * fadeOut
                layer.translateBy(x: spotX, y: spotY)
                layer.rotate(by: .degrees(200 * life + order * 40))
                layer.scaleBy(x: 1.3, y: 1.3)
                layer.draw(petal, at: .zero)
            }
            for index in 0..<Self.sparkles {
                let born = 0.3 + Double(index) * 0.07
                let life = PlusCelebration.progress(time, from: born, to: born + 0.7)
                guard life > 0, life < 1 else { continue }
                let order = Double(index)
                let spotX = size.width * (0.12 + 0.76 * frac(order * 0.4142 + 0.2))
                let spotY = size.height * (0.70 - 0.22 * frac(order * 0.73)) - CGFloat(life) * 40
                let pulse = sin(.pi * life)
                var layer = context
                layer.opacity = pulse * fadeOut
                layer.translateBy(x: spotX, y: spotY)
                layer.rotate(by: .degrees(90 * life))
                layer.scaleBy(x: 0.6 + pulse, y: 0.6 + pulse)
                layer.draw(star, at: .zero)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func frac(_ value: Double) -> Double { value - floor(value) }
}

#if DEBUG
#Preview("Meadow+") { PlusCelebrationView(variant: .member) }
#Preview("Founding, landed") { PlusCelebrationView(variant: .founding, frozenAt: 1.4) }
#endif
