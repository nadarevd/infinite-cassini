#if DEBUG
import Foundation
import Observation
import OSLog
import SwiftUI
import UIKit

/// Debug builds only: a trail of what background auto-plant saw and did, so a
/// device test reads as a list instead of a guess. Each line also goes to the
/// unified log (subsystem com.dnadarevic.Meadow, category auto-plant) at
/// notice level, and to Library/Caches/autoplant-diagnostics.log in the app
/// container so a run survives the app being killed. A new background stretch
/// starts a new session; the screen shows the newest sessions first.
@MainActor
@Observable
final class AutoPlantDiagnostics {
    static let shared = AutoPlantDiagnostics()

    struct Entry: Identifiable, Equatable {
        enum Kind: String { case session, fix, music, decision, plant, gate, state, lifecycle }
        let id = UUID()
        let time: Date
        let kind: Kind
        let text: String
        let appState: String
    }

    private(set) var entries: [Entry] = []
    private static let log = Logger(subsystem: "com.dnadarevic.Meadow", category: "auto-plant")
    private static let cap = 2000

    /// Last music line written, so the 5 s timer does not repeat itself.
    private var lastMusic: String?
    private var lastMusicAt = Date.distantPast
    private var lastGate: String?
    private var lastDecision: String?
    private var lifecycleObservers: [NSObjectProtocol] = []

    static var fileURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("autoplant-diagnostics.log")
    }

    /// "background, locked" and the like. Locked means data protection is on,
    /// which is only true with a passcode set.
    static var appState: String {
        let app = UIApplication.shared
        let state = switch app.applicationState {
        case .active: "active"
        case .inactive: "inactive"
        case .background: "background"
        @unknown default: "unknown"
        }
        return state + (app.isProtectedDataAvailable ? "" : ", locked")
    }

    init() {
        // The previous run, so a relaunch after a killed session still shows it.
        if let text = try? String(contentsOf: Self.fileURL, encoding: .utf8) {
            entries = text.split(separator: "\n").suffix(Self.cap).map {
                Entry(time: .distantPast, kind: .state, text: String($0), appState: "")
            }
        }
        observeLifecycle()
    }

    /// When the app is suspended, woken, or killed is the likeliest reason a
    /// song went unplanted overnight, and nothing else records it. A launch
    /// after a kill shows as a new "launched" line with no "terminating".
    private func observeLifecycle() {
        record(.lifecycle, "app launched or diagnostics started")
        let center = NotificationCenter.default
        let events: [(Notification.Name, String)] = [
            (UIApplication.didEnterBackgroundNotification, "entered background"),
            (UIApplication.willEnterForegroundNotification, "entering foreground"),
            (UIApplication.willTerminateNotification, "terminating"),
            (UIApplication.didReceiveMemoryWarningNotification, "memory warning"),
            (UIApplication.protectedDataWillBecomeUnavailableNotification, "phone locking (protected data off)"),
            (UIApplication.protectedDataDidBecomeAvailableNotification, "phone unlocked (protected data on)"),
        ]
        lifecycleObservers = events.map { name, text in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.record(.lifecycle, text) }
            }
        }
    }

    func record(_ kind: Entry.Kind, _ text: String) {
        let entry = Entry(time: .now, kind: kind, text: text, appState: Self.appState)
        entries.append(entry)
        if entries.count > Self.cap { entries.removeFirst(entries.count - Self.cap) }
        Self.log.notice("diag \(kind.rawValue, privacy: .public): \(text, privacy: .public) [\(entry.appState, privacy: .public)]")
        append(Self.line(entry))
    }

    // MARK: - Hooks

    func sessionStarted(_ reason: String) { record(.session, "=== background session started (\(reason))") }
    func sessionEnded(_ reason: String) { record(.session, "=== background session ended (\(reason))") }

    func fix(accuracy: Double, inSession: Bool) {
        record(.fix, String(format: "fix acc=%.0fm session=%@", accuracy, inSession ? "yes" : "no"))
    }

    func music(title: String?, artist: String?, playing: Bool, elapsed: TimeInterval?) {
        let song = title.map { "\($0) / \(artist ?? "?")" } ?? "nothing"
        let key = "\(song) \(playing)"
        // A line per change, and one every 30 s while the same song plays.
        guard key != lastMusic || Date.now.timeIntervalSince(lastMusicAt) >= 30 else { return }
        lastMusic = key
        lastMusicAt = .now
        let at = elapsed.map { String(format: " at %.0fs", $0) } ?? ""
        record(.music, "now playing: \(song)\(playing ? "" : " (paused)")\(at)")
    }

    /// The gate before the rule: logged once per change.
    func gate(_ text: String) {
        guard text != lastGate else { return }
        lastGate = text
        record(.gate, text)
    }

    /// Logged when the decision or the song changes: the 5 s timer asks
    /// again and again, and a line per tick pushed an evening's worth of
    /// history out of the 2000-line window within hours.
    func decision(_ decision: AutoPlantRule.Decision, song: String? = nil) {
        let text: String
        switch decision {
        case .plant(let id): text = "decision: plant \(id)"
        case .skip(let why): text = "decision: skipped (\(why))"
        }
        let key = "\(text) \(song ?? "-")"
        guard key != lastDecision else { return }
        lastDecision = key
        record(.decision, text + (song.map { " song=\($0)" } ?? ""))
    }

    /// An evaluation that did not run the rule at all: a plant already in
    /// flight, so the tick was dropped.
    func busy() { record(.decision, "evaluation dropped: a plant is already in flight") }

    func clear() {
        entries = []
        lastMusic = nil
        lastGate = nil
        lastDecision = nil
        try? FileManager.default.removeItem(at: Self.fileURL)
    }

    var fileText: String {
        (try? String(contentsOf: Self.fileURL, encoding: .utf8)) ?? ""
    }

    // MARK: - File

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    private static func line(_ entry: Entry) -> String {
        "\(formatter.string(from: entry.time)) [\(entry.appState)] \(entry.kind.rawValue): \(entry.text)"
    }

    private func append(_ line: String) {
        let data = Data((line + "\n").utf8)
        let url = Self.fileURL
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
        } else {
            // No complete file protection: it is written while the phone is locked.
            try? data.write(to: url, options: .noFileProtection)
        }
    }

    /// For the screen: entries with a real time are this run's; the rest
    /// came from the file and are already formatted.
    func display(_ entry: Entry) -> String {
        entry.time == .distantPast ? entry.text : Self.line(entry)
    }
}

/// Settings › Developer › Auto-plant diagnostics. Newest first.
struct AutoPlantDiagnosticsView: View {
    @Environment(AppModel.self) private var model
    @State private var diagnostics = AutoPlantDiagnostics.shared

    var body: some View {
        List {
            Section("Gates now") {
                let watch = model.backgroundWatch
                gateRow("Auto-plant on + Apple Music", watch.autoPlant)
                gateRow("Music access", watch.musicAuthorized)
                gateRow("Meadow+ and background switch", watch.plantsInBackground)
                gateRow("Location: Always", watch.authorizedAlways)
                gateRow("Home zone set", watch.hasHome)
                gateRow("Background plants today < \(AutoPlantRule.backgroundDailyCap) (\(watch.backgroundPlantsToday))",
                        watch.backgroundPlantsToday < AutoPlantRule.backgroundDailyCap)
                gateRow("Holds background location", watch.holdsLocation)
                gateRow("Precise location", model.location.isPrecise)
            }
            Section {
                ForEach(diagnostics.entries.reversed()) { entry in
                    Text(diagnostics.display(entry))
                        .font(.caption.monospaced())
                        .foregroundStyle(color(entry))
                }
            } header: {
                Text("Log (\(diagnostics.entries.count))")
            }
        }
        .navigationTitle("Auto-plant diagnostics")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: diagnostics.fileText) { Image(systemName: "square.and.arrow.up") }
                Button("Clear", role: .destructive) { diagnostics.clear() }
            }
        }
    }

    private func gateRow(_ title: String, _ ok: Bool) -> some View {
        Label(title, systemImage: ok ? "checkmark.circle.fill" : "xmark.circle")
            .foregroundStyle(ok ? .green : .red)
    }

    private func color(_ entry: AutoPlantDiagnostics.Entry) -> Color {
        if entry.text.contains("PLANTED") { return .green }
        switch entry.kind {
        case .session: return .blue
        case .plant: return .orange
        default: return .primary
        }
    }
}
#endif
