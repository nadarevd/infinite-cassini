import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Meadow's green, repeated here because the extension cannot see the app's
/// `Theme`. Keep the two in step.
private let meadowGreen = Color(red: 0.26, green: 0.78, blue: 0.48)
/// The dark field the Lock Screen presentation sits on.
private let meadowNight = Color(red: 0.05, green: 0.09, blue: 0.07)

/// The auto-collect session, drawn wherever iOS puts a Live Activity.
///
/// Every moving part is drawn by the system from dates — the countdown with
/// `Text(timerInterval:)`, the minimal ring with `ProgressView(timerInterval:)`
/// — so the app only has to update the activity when something actually
/// happens, which is a seed being collected.
struct CollectLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CollectActivityAttributes.self) { context in
            CollectLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(meadowNight)
                .activitySystemActionForegroundColor(meadowGreen)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    CountBadge(count: context.state.collectedCount)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    EndsLabel(endsAt: context.attributes.endsAt)
                        .font(.subheadline.weight(.semibold))
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        LastSeedLabel(state: context.state)
                        Spacer(minLength: 0)
                        StopButton()
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: "leaf.fill")
                        .foregroundStyle(meadowGreen)
                    Text("\(context.state.collectedCount)")
                        .fontWeight(.semibold)
                        .contentTransition(.numericText())
                }
            } compactTrailing: {
                CompactCountdown(endsAt: context.attributes.endsAt)
            } minimal: {
                SessionRing(attributes: context.attributes, count: context.state.collectedCount)
            }
            .keylineTint(meadowGreen)
        }
    }
}

// MARK: - Lock Screen

/// The Lock Screen banner, which is also what the expanded island says: how
/// many, what came last, how long is left, and a way to stop.
struct CollectLockScreenView: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            CountBadge(count: state.collectedCount)
            VStack(alignment: .leading, spacing: 4) {
                Text("Auto-collecting")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(meadowGreen)
                LastSeedLabel(state: state)
                EndsLabel(endsAt: attributes.endsAt)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            StopButton()
        }
        .padding(16)
        .foregroundStyle(.white)
    }
}

// MARK: - Pieces

/// The count, in a green disc with the leaf.
private struct CountBadge: View {
    let count: Int

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "leaf.fill")
                .font(.caption)
            Text("\(count)")
                .font(.title2.weight(.bold))
                .contentTransition(.numericText())
        }
        .foregroundStyle(meadowNight)
        .frame(width: 52, height: 52)
        .background(meadowGreen, in: .circle)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) seeds collected")
    }
}

/// The latest seed, or a line that says one is being looked for.
private struct LastSeedLabel: View {
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        if let title = state.lastSeedTitle {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.headline)
                    .lineLimit(1)
                if let artist = state.lastSeedArtist {
                    Text(artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        } else {
            Text("Walk on, seeds are picked up as you pass")
                .font(.subheadline)
                .lineLimit(2)
        }
    }
}

/// "Ends in 1:42", ticking on its own, or "Until you stop".
private struct EndsLabel: View {
    let endsAt: Date?

    var body: some View {
        if let endsAt, endsAt > .now {
            HStack(spacing: 4) {
                Text("Ends in")
                Text(timerInterval: Date.now...endsAt, countsDown: true)
                    .monospacedDigit()
            }
        } else if endsAt == nil {
            Text("Until you stop")
        } else {
            Text("Ending")
        }
    }
}

/// The right side of the compact island, which has room for a clock and
/// nothing else.
private struct CompactCountdown: View {
    let endsAt: Date?

    var body: some View {
        if let endsAt, endsAt > .now {
            Text(timerInterval: Date.now...endsAt, countsDown: true)
                .monospacedDigit()
                .foregroundStyle(meadowGreen)
                .frame(maxWidth: 52)
        } else {
            Image(systemName: "infinity")
                .foregroundStyle(meadowGreen)
        }
    }
}

/// The minimal presentation: a ring emptying toward the end time with the
/// count inside, the way the Timer app sits beside a shared island. A session
/// with no end draws a full ring.
private struct SessionRing: View {
    let attributes: CollectActivityAttributes
    let count: Int

    var body: some View {
        ZStack {
            if let endsAt = attributes.endsAt, endsAt > attributes.startedAt {
                ProgressView(timerInterval: attributes.startedAt...endsAt, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(meadowGreen)
            } else {
                Circle().stroke(meadowGreen, lineWidth: 2.5)
            }
            Text("\(count)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(meadowGreen)
        }
    }
}

/// Ends the session from the Lock Screen. Runs `StopCollectingIntent` in the
/// app's process.
private struct StopButton: View {
    var body: some View {
        Button(intent: StopCollectingIntent()) {
            Image(systemName: "stop.fill")
                .font(.body.weight(.bold))
                .frame(width: 20, height: 20)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.circle)
        .tint(meadowGreen)
        .foregroundStyle(meadowNight)
        .accessibilityLabel("Stop auto-collect")
    }
}

// MARK: - Previews

extension CollectActivityAttributes {
    fileprivate static var preview: CollectActivityAttributes {
        CollectActivityAttributes(startedAt: .now.addingTimeInterval(-40 * 60),
                                  endsAt: .now.addingTimeInterval(80 * 60))
    }
}

extension CollectActivityAttributes.ContentState {
    fileprivate static let empty = Self(collectedCount: 0, lastSeedTitle: nil, lastSeedArtist: nil)
    fileprivate static let seven = Self(collectedCount: 7, lastSeedTitle: "Midnight City", lastSeedArtist: "M83")
}

#Preview("Lock Screen", as: .content, using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.empty
    CollectActivityAttributes.ContentState.seven
}

#Preview("Expanded", as: .dynamicIsland(.expanded), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.seven
}

#Preview("Compact", as: .dynamicIsland(.compact), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.seven
}

#Preview("Minimal", as: .dynamicIsland(.minimal), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.seven
}
