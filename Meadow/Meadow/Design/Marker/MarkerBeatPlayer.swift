import SwiftUI

/// Plays a lifecycle beat on a marker. At rest (no beat) the timeline is
/// paused and the marker draws as it always did: no per-frame work. The
/// structure never changes with the beat, so the marker underneath keeps its
/// identity (its artwork and select motion) when a beat starts or ends.
struct MarkerBeatPlayer<Marker: View>: View {
    var beat: MarkerBeat?
    var style: MarkerLifecycleStyle = .sprout
    /// Given the count bubble's scale, for a cluster's pulse.
    @ViewBuilder var marker: (_ countScale: CGFloat) -> Marker

    var body: some View {
        TimelineView(.animation(paused: beat == nil)) { context in
            let frame = MarkerBeatFrame(beat, at: context.date, style: style)
            marker(frame.countScale)
                .scaleEffect(frame.scale, anchor: MarkerGeometry.anchorUnit)
                .offset(y: frame.lift)
                .opacity(frame.opacity)
                .overlay(alignment: .topLeading) {
                    if frame.drawsGround { MarkerGround(frame: frame) }
                }
        }
    }
}

/// What a beat draws on the ground at the terminal: the soil ring, your
/// falling seed, and the collect's reward sprout. Built only during a beat.
private struct MarkerGround: View {
    var frame: MarkerBeatFrame

    var body: some View {
        let terminal = MarkerGeometry.anchor
        ZStack(alignment: .topLeading) {
            Ellipse()
                .stroke(Color.primary.opacity(frame.ringOpacity), lineWidth: 1.5)
                .frame(width: frame.ringWidth, height: frame.ringWidth / 3)
                .position(terminal)
            Ellipse()
                .fill(Color.primary.opacity(frame.seedOpacity))
                .frame(width: 8, height: 10)
                .position(x: terminal.x, y: terminal.y + frame.seedY)
            RewardSprout()
                .fill(Color.accentColor)
                .frame(width: 12, height: 12)
                .scaleEffect(frame.sproutGrowth, anchor: .bottom)
                .opacity(frame.sproutOpacity)
                .position(x: terminal.x, y: terminal.y - 6 - frame.sproutRise)
        }
        .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The collect's 12 pt two-leaf sprout: a stem and a leaf either side.
struct RewardSprout: Shape {
    func path(in rect: CGRect) -> Path {
        let width = rect.width, height = rect.height
        var path = Path()
        path.addRoundedRect(in: CGRect(x: rect.midX - width * 0.06, y: rect.minY + height * 0.4,
                                       width: width * 0.12, height: height * 0.6),
                            cornerSize: CGSize(width: width * 0.06, height: width * 0.06))
        for side in [-1.0, 1.0] {
            let base = CGPoint(x: rect.midX, y: rect.minY + height * 0.5)
            let tip = CGPoint(x: rect.midX + side * width * 0.5, y: rect.minY + height * 0.05)
            path.move(to: base)
            path.addQuadCurve(to: tip, control: CGPoint(x: rect.midX + side * width * 0.05, y: rect.minY))
            path.addQuadCurve(to: base,
                              control: CGPoint(x: rect.midX + side * width * 0.5, y: rect.minY + height * 0.5))
        }
        return path
    }
}
