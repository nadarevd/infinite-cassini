import SwiftUI

/// The discovery radar: rings around you, records sitting in them.
///
/// Shared by the permissions step, which uses it to argue for location, and the
/// song step, where it orbits. One drawing, two jobs — the alternative was a
/// second illustration that had to be kept looking like the first.
struct SignupRadar: View {
    /// Covers to scatter in the rings.
    var covers: [String]
    /// Turning covers travel the rings like a solar system; still ones sit
    /// where they were planted.
    var isOrbiting: Bool = false
    /// Dimmed when what the radar is describing is not switched on yet.
    var isLive: Bool = true
    var diameter: CGFloat = 96

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double = 0

    /// Each cover gets its own ring and its own starting place, so they never
    /// line up into a row.
    private var orbits: [(radius: CGFloat, phase: Double, period: Double)] {
        [(diameter * 0.68, 0, 26), (diameter * 0.99, 140, 38), (diameter * 1.28, 255, 50)]
    }

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(Meadow.ink.opacity(index == 0 ? 0.16 : 0.08),
                            style: StrokeStyle(lineWidth: 1, dash: index == 2 ? [3, 5] : []))
                    .frame(width: diameter + CGFloat(index) * diameter * 0.66,
                           height: diameter + CGFloat(index) * diameter * 0.66)
            }

            Circle()
                .fill(Meadow.accent.opacity(0.16))
                .frame(width: diameter, height: diameter)

            Circle()
                .fill(Meadow.accent)
                .frame(width: diameter * 0.34, height: diameter * 0.34)
                .overlay(MeadowMark(height: diameter * 0.17, tint: Meadow.onAccent))
                .shadow(color: Meadow.accent.opacity(0.35), radius: 8, y: 3)

            ForEach(Array(covers.prefix(orbits.count).enumerated()), id: \.offset) { index, asset in
                planted(asset, in: orbits[index])
            }
        }
        .frame(width: diameter * 2.4, height: diameter * 2.4)
        .onAppear { start() }
        .onChange(of: isOrbiting) { _, _ in start() }
        .accessibilityHidden(true)
    }

    private func planted(_ asset: String, in orbit: (radius: CGFloat, phase: Double, period: Double)) -> some View {
        let turn = isOrbiting && !reduceMotion ? angle * (26 / orbit.period) : 0
        let radians = (orbit.phase + turn) * .pi / 180
        return Image(asset)
            .resizable()
            .scaledToFill()
            .frame(width: diameter * 0.42, height: diameter * 0.42)
            .clipShape(RoundedRectangle(cornerRadius: diameter * 0.13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: diameter * 0.13, style: .continuous)
                .strokeBorder(.white.opacity(0.9), lineWidth: 2))
            .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
            // Dimmed until the thing the radar is arguing for is switched on:
            // these are the seeds you cannot see yet.
            .saturation(isLive ? 1 : 0.15)
            .opacity(isLive ? 1 : 0.55)
            .offset(x: orbit.radius * cos(radians), y: orbit.radius * sin(radians))
    }

    private func start() {
        guard isOrbiting, !reduceMotion else { return }
        withAnimation(.linear(duration: 26).repeatForever(autoreverses: false)) {
            angle = 360
        }
    }
}
