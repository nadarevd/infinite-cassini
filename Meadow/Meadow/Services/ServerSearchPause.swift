import Foundation

/// When the song search stops asking Meadow's server and goes straight to iTunes.
///
/// A server that hangs or fails made every signed-in search wait for it before
/// iTunes could answer. After a timeout or a 5xx the server is skipped for a few
/// minutes. A refused session (401) is not the server being down, and the next
/// sign-in fixes it, so it does not pause anything.
actor ServerSearchPause {
    /// Shared by every copy of the catalogue, like its lookup cache: the
    /// catalogue is a value type, and a fresh one must not forget an outage.
    static let shared = ServerSearchPause()

    /// The deadline in `ITunesCatalog.serverFirst` ran out.
    struct TimedOut: Error {}

    static let length: TimeInterval = 5 * 60

    private var until: Date?

    func allows(now: Date = .now) -> Bool { Self.allows(until: until, now: now) }

    func record(_ error: Error, now: Date = .now) {
        if let next = Self.pause(after: error, now: now) { until = next }
    }

    // MARK: - The decision, pure

    static func allows(until: Date?, now: Date) -> Bool {
        until.map { now >= $0 } ?? true
    }

    /// When to ask the server again after `error`, or nil to keep asking.
    static func pause(after error: Error, now: Date) -> Date? {
        switch error {
        case is TimedOut:
            return now.addingTimeInterval(length)
        case let url as URLError where url.code == .timedOut:
            return now.addingTimeInterval(length)
        case AuthError.http(let status, _, _) where status >= 500:
            return now.addingTimeInterval(length)
        default:
            return nil
        }
    }
}
