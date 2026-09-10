import Foundation
import CoreLocation

/// Whether a seed can be picked up right now, and if not, why not.
///
/// This question used to be answered in six places — `AppModel.collect`,
/// `AppModel.autoCollectNearby`, `SeedDetailSheet`, `SeedPlayerView`, and both
/// backends — and no two agreed. The player offered a Collect button on an
/// expired seed because expiry was an `if/else` branch it never reached; the
/// manual path checked distance and nothing else; auto-collect checked four
/// conditions; the production backend checked none.
///
/// So it is answered once, here. Callers ask, they do not decide.
enum SeedReach: Equatable {
    /// Close enough, and nothing else is in the way.
    case collectable
    /// Known position, but outside `GameRules.collectRadius`. Carries the
    /// current distance so callers can say how far without measuring again.
    case tooFar(CLLocationDistance)
    /// No GPS fix yet. Deliberately *not* `tooFar`: "we don't know where you
    /// are" and "you are known to be far" read the same to a caller that
    /// conflates them, and the app spent a launch telling people to walk
    /// closer before it had any idea where they were standing.
    case locationUnknown
    /// Past `expiresAt`.
    case expired
    /// Planted by the viewer. You cannot collect your own seed.
    case ownSeed
    /// Already in the viewer's garden.
    case alreadyCollected
}

extension SeedReach {
    var isCollectable: Bool { self == .collectable }

    /// Whether waiting or walking could still turn this into `.collectable`.
    ///
    /// A settled verdict is final: no amount of standing still or walking
    /// closer un-expires a seed, un-plants your own, or un-collects one you
    /// already have. Screens need this to choose between an *action* people
    /// can complete and a *statement* of fact — a disabled Collect button
    /// says "keep walking", which is a lie on an expired seed.
    var isSettled: Bool {
        switch self {
        case .expired, .ownSeed, .alreadyCollected:   true
        case .collectable, .tooFar, .locationUnknown: false
        }
    }

    /// How far away, when that is known and worth saying. `nil` whenever the
    /// verdict does not rest on a distance, so callers cannot accidentally
    /// report "0 m" for "we never measured".
    var distance: CLLocationDistance? {
        if case .tooFar(let metres) = self { metres } else { nil }
    }

    /// What to tell somebody standing in front of the seed. Owned here so the
    /// copy cannot drift from the rule that produced it — screens render this
    /// string, they do not substitute their own.
    var actionLabel: String {
        switch self {
        case .collectable:      "Collect"
        case .tooFar:           "Too far away"
        case .locationUnknown:  "Locating…"
        case .expired:          "Expired"
        case .ownSeed:          "Your seed"
        case .alreadyCollected: "Collected"
        }
    }

    var symbolName: String {
        switch self {
        case .collectable:      "basket.fill"
        case .tooFar:           "figure.walk"
        case .locationUnknown:  "location.slash"
        case .expired:          "clock.badge.xmark"
        case .ownSeed:          "leaf.fill"
        case .alreadyCollected: "checkmark.seal.fill"
        }
    }
}

extension Seed {

    /// Why this seed can or cannot be collected from `coordinate`.
    ///
    /// **Ordering matters, and it is deliberate:** reasons that walking cannot
    /// fix come first. Telling somebody to walk closer to a seed they already
    /// collected — or that expired an hour ago — is the one answer that wastes
    /// their time, and it is exactly what the old branch orders did.
    ///
    /// Pass `nil` for `coordinate` to ask only the questions that do not
    /// depend on where the phone is; a backend validating the same rule has no
    /// fix to offer, and `.locationUnknown` is the honest answer for it.
    ///
    /// `now` is threaded through to `isExpired(at:)` rather than read here, so
    /// the expiry boundary can be exercised. It defaults, so no call site has
    /// to care.
    func reach(from coordinate: CLLocationCoordinate2D?,
               viewer: UUID,
               now: Date = .now) -> SeedReach {
        if isCollectedByMe { return .alreadyCollected }
        if planterID == viewer { return .ownSeed }
        if isExpired(at: now) { return .expired }
        guard let coordinate else { return .locationUnknown }

        let metres = distance(from: coordinate)
        return metres <= GameRules.collectRadius ? .collectable : .tooFar(metres)
    }
}
