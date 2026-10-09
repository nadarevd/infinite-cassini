import SwiftUI

/// How far through the preview we are: a thin bar, then elapsed and remaining.
///
/// Read-only. A preview is thirty seconds long, and scrubbing inside one is
/// not worth a control people would mistake for seeking the whole song.
struct PlaybackProgressBar: View {
    var elapsed: TimeInterval
    var duration: TimeInterval

    /// What iTunes previews run to, for the moments before the item reports
    /// its own duration — and for a seed whose song is not the one playing,
    /// which should still show the length it would play for.
    static let previewLength: TimeInterval = 30

    /// Whole seconds, rounded down, and the remainder taken from those — so
    /// the two sides always add up to the length.
    private var elapsedSeconds: Int { Int(max(0, elapsed).rounded(.down)) }
    private var totalSeconds: Int { Int(max(0, duration).rounded()) }

    private var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(elapsed / duration, 0), 1))
    }

    var body: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(.white.opacity(0.2))
                .frame(height: 6)
                .overlay(alignment: .leading) {
                    GeometryReader { bar in
                        Capsule()
                            .fill(.white)
                            .frame(width: bar.size.width * progress)
                    }
                }
                // The player ticks every quarter second; easing between ticks
                // keeps the bar gliding instead of stepping.
                .animation(.linear(duration: 0.25), value: progress)

            HStack {
                Text(Self.clock(elapsedSeconds))
                Spacer(minLength: 8)
                Text("- \(Self.clock(max(0, totalSeconds - elapsedSeconds)))")
            }
            .scaledFont(12, weight: .medium, relativeTo: .caption)
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.4))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Self.clock(elapsedSeconds)) of \(Self.clock(totalSeconds))")
    }

    /// "0:13".
    private static func clock(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }
}

#Preview {
    VStack(spacing: 20) {
        PlaybackProgressBar(elapsed: 0, duration: 30)
        PlaybackProgressBar(elapsed: 13, duration: 30)
        PlaybackProgressBar(elapsed: 30, duration: 30)
    }
    .padding()
    .background(.black)
}
