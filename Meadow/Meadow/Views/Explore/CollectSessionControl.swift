import SwiftUI

/// The map's auto-collect button.
///
/// Idle, it is a glass circle that opens a duration menu. Running, it becomes
/// a pill with the time left, and tapping it stops the session, so the thing
/// that started it is the thing that ends it.
struct CollectSessionButton: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.collectSession
        if session.isRunning {
            Button { session.end(.stopped) } label: {
                // At large text sizes or in a full bar the count goes first,
                // then the seconds, then the time (the ring still shows it),
                // and only then the ring (the button is still labelled
                // "Stop" for VoiceOver).
                ViewThatFits(in: .horizontal) {
                    pill(session, stop: true, seconds: true, count: true)
                    pill(session, stop: true, seconds: true, count: false)
                    pill(session, stop: true, seconds: false, count: false)
                    // With every button on (Meadow+), the bar has a circle's
                    // room: the ring alone, Figma's Collecting glyph (802:40865).
                    pill(session, stop: true, seconds: false, count: false, time: false)
                    pill(session, stop: false, seconds: false, count: false)
                }
                .padding(.leading, 7)
                .padding(.trailing, 8)
                .frame(height: 40)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            // Figma option B (810:912): plain glass, no tint; the ring says it is running.
            .glassEffect(.regular.interactive(), in: .capsule)
            // First claim on the bar's free width, so the ring and count show
            // whenever they fit rather than the bar splitting it evenly.
            .layoutPriority(1)
            .accessibilityLabel("Stop auto-collect, \(session.collectedCount) collected")
            .animation(.bouncy, value: session.collectedCount)
        } else {
            Menu {
                CollectSessionMenuItems()
            } label: {
                // A basket, not a leaf: with a leaf people read it as
                // auto-plant, which is a different switch in the tools menu.
                ExploreGlyph.autoCollect
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Auto-collect")
        }
    }

    private func pill(_ session: CollectSession, stop: Bool, seconds: Bool, count: Bool,
                      time: Bool = true) -> some View {
        HStack(spacing: 8) {
            if stop {
                CollectRunningGlyph(startedAt: session.startedAt, endsAt: session.endsAt)
            }
            if time {
                CollectSessionRemaining(endsAt: session.endsAt, showsSeconds: seconds)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Meadow.ink)
            }
            if count {
                Text("\(session.collectedCount)")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Meadow.ink.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                    .foregroundStyle(Meadow.ink)
                    .contentTransition(.numericText())
            }
        }
    }
}

/// The duration choices, shared by the map's menu and Settings.
struct CollectSessionMenuItems: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(CollectSession.Duration.allCases) { duration in
                Button(duration.label) { model.collectSession.start(duration) }
            }
        } header: {
            Text("Auto-collect while you walk · uses more battery while on")
        }
    }
}

/// "1:42:10" left, ticking by itself, or "On" when the session has no end.
struct CollectSessionRemaining: View {
    let endsAt: Date?
    var showsSeconds = true

    var body: some View {
        if let endsAt, endsAt > .now {
            if showsSeconds {
                Text(timerInterval: Date.now...endsAt, countsDown: true)
            } else {
                // "0:59" rather than a word-spelled duration. Ticks on whole
                // minutes before `endsAt`, so each frame shows the exact
                // minutes left, rounded up like any countdown.
                TimelineView(.periodic(from: endsAt.addingTimeInterval(-86_400), by: 60)) { context in
                    Text(Duration.seconds(max(0, endsAt.timeIntervalSince(context.date)))
                        .formatted(.time(pattern: .hourMinute(padHourToLength: 1))))
                }
            }
        } else {
            Text("On")
        }
    }
}

/// The Settings row: the same menu when idle, a stop button when running.
struct CollectSessionSettingsRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let session = model.collectSession
        if session.isRunning {
            Button(role: .destructive) { session.end(.stopped) } label: {
                HStack {
                    Text("Stop auto-collect session")
                    Spacer()
                    CollectSessionRemaining(endsAt: session.endsAt)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
        } else {
            Menu {
                CollectSessionMenuItems()
            } label: {
                Text("Start auto-collect session")
            }
            .disabled(!model.settings.autoCollectEnabled)
        }
    }
}
