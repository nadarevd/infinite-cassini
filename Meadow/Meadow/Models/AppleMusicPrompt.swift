import Foundation

/// When the map's "Listening in Apple Music?" card is shown.
///
/// It used to be one flag, set by either button, so a single "Not now" (or a
/// tap made while reaching for the map) hid the feature for good, and the only
/// other way in was a Settings switch nobody was told about. Now a dismissal
/// earns one more look, a few days later, and then it stays away. Saying yes
/// ends it at once; so does the feature already being on.
struct AppleMusicPrompt: Equatable {
    /// How long after the first "Not now" the card comes back, once.
    static let reappearAfter: TimeInterval = 3 * 24 * 60 * 60

    var dismissals = 0
    var lastDismissed: Date?
    var accepted = false

    func isShown(featureOn: Bool, now: Date = .now) -> Bool {
        guard !featureOn, !accepted else { return false }
        switch dismissals {
        case 0: return true
        case 1: return now.timeIntervalSince(lastDismissed ?? .distantPast) >= Self.reappearAfter
        default: return false
        }
    }

    mutating func dismiss(now: Date = .now) {
        dismissals += 1
        lastDismissed = now
    }

    mutating func accept() { accepted = true }
}

extension AppleMusicPrompt {
    private enum Keys {
        static let dismissals = "meadow.appleMusicPrompt.dismissals"
        static let lastDismissed = "meadow.appleMusicPrompt.lastDismissed"
        static let accepted = "meadow.appleMusicPrompt.accepted"
        /// The old one-flag version. Either button set it, so it cannot say
        /// which was pressed: read as one dismissal long ago, which shows the
        /// card once more to everyone who saw it before.
        static let legacyDismissed = "meadow.appleMusicExplainerDismissed"
    }

    static func load(from defaults: UserDefaults = .standard) -> AppleMusicPrompt {
        var prompt = AppleMusicPrompt(
            dismissals: defaults.integer(forKey: Keys.dismissals),
            lastDismissed: defaults.object(forKey: Keys.lastDismissed) as? Date,
            accepted: defaults.bool(forKey: Keys.accepted))
        if prompt.dismissals == 0, defaults.bool(forKey: Keys.legacyDismissed) {
            prompt.dismissals = 1
            prompt.lastDismissed = .distantPast
        }
        return prompt
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(dismissals, forKey: Keys.dismissals)
        defaults.set(lastDismissed, forKey: Keys.lastDismissed)
        defaults.set(accepted, forKey: Keys.accepted)
        defaults.removeObject(forKey: Keys.legacyDismissed)
    }
}
