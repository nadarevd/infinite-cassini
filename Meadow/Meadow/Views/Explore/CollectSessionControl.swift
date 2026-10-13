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
                // The time left always wins: at large text sizes the count
                // goes first, then the seconds, then the stop glyph (the
                // button is still labelled "Stop" for VoiceOver).
                ViewThatFits(in: .horizontal) {
                    pill(session, stop: true, seconds: true, count: true)
                    pill(session, stop: true, seconds: true, count: false)
                    pill(session, stop: true, seconds: false, count: false)
                    pill(session, stop: false, seconds: false, count: false)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.tint(Theme.meadowGreen.opacity(0.45)).interactive(), in: .capsule)
            .accessibilityLabel("Stop auto-collect, \(session.collectedCount) collected")
            .animation(.bouncy, value: session.collectedCount)
        } else {
            Menu {
                CollectSessionMenuItems()
            } label: {
                // A basket, not a leaf: with a leaf people read it as
                // auto-plant, which is a different switch in the tools menu.
                Image(systemName: "basket")
                    .font(.title3)
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Auto-collect")
        }
    }

    private func pill(_ session: CollectSession, stop: Bool, seconds: Bool, count: Bool) -> some View {
        HStack(spacing: 6) {
            if stop {
                Image(systemName: "stop.fill")
                    .font(.caption.weight(.bold))
            }
            CollectSessionRemaining(endsAt: session.endsAt, showsSeconds: seconds)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
            if count {
                Text("\(session.collectedCount)")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.meadowGreen, in: Capsule())
                    .foregroundStyle(.black)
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
