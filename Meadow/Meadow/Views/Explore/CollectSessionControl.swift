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
                HStack(spacing: 6) {
                    Image(systemName: "stop.fill")
                        .font(.caption.weight(.bold))
                    CollectSessionRemaining(endsAt: session.endsAt)
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    Text("\(session.collectedCount)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Theme.meadowGreen, in: Capsule())
                        .foregroundStyle(.black)
                        .contentTransition(.numericText())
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
                Image(systemName: "leaf.arrow.triangle.circlepath")
                    .font(.title3)
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Auto-collect")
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

    var body: some View {
        if let endsAt, endsAt > .now {
            Text(timerInterval: Date.now...endsAt, countsDown: true)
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
        }
    }
}
