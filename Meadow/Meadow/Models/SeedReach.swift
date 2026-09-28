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

/// How much of a seed you are allowed to see from where you stand.
///
/// Deliberately separate from `SeedReach`: "can I see the song" and "can I
/// pick it up" are two questions with two radii, and folding them into one
/// verdict is how a 60 m seed would end up either hidden or collectable.
enum SeedVisibility: Equatable {
    /// On the map, but song and artwork are withheld. Between
    /// `GameRules.revealRadius` and `GameRules.discoveryRadius`, or position
    /// unknown.
    case mystery
    /// Song, artwork and the player are available.
    case revealed

    var isRevealed: Bool { self == .revealed }
}

extension Seed {

    /// Whether this seed shows its song from `coordinate`.
    ///
    /// Your own seeds and seeds already in your garden are always revealed —
    /// you know what they are, and hiding them would only read as a bug. A
    /// copy that arrived without its song stays `.mystery` regardless. With
    /// no fix, everything else stays a mystery: guessing "close" is the one
    /// mistake that leaks something.
    func visibility(from coordinate: CLLocationCoordinate2D?,
                    viewer: UUID) -> SeedVisibility {
        // A copy with no song cannot show one, however close you are; the map
        // keeps it a mystery until the refetch that crossing 80 m triggers.
        if isTrackWithheld { return .mystery }
        if isCollectedByMe || planterID == viewer { return .revealed }
        guard let coordinate else { return .mystery }
        return distance(from: coordinate) <= GameRules.revealRadius ? .revealed : .mystery
    }
}

extension MusicTrack {
    /// What a backend sends in place of the song for a seed you are too far
    /// away to see. A real, valid track — every screen can still render a
    /// `Seed` — that says nothing about the one actually planted. The id is
    /// how the client recognises it and knows to refetch once it is close.
    static let withheld = MusicTrack(provider: .previewCatalog,
                                     providerTrackID: "meadow.withheld",
                                     title: "Something's planted here",
                                     artistName: "Get closer")

    var isWithheld: Bool { providerTrackID == Self.withheld.providerTrackID }
}

extension Seed {
    /// This copy of the seed was fetched from outside `GameRules.revealRadius`
    /// and carries `MusicTrack.withheld` rather than its song.
    var isTrackWithheld: Bool { track.isWithheld }

    /// A copy with the song, artwork and message removed, as a backend sends
    /// it to somebody standing outside `GameRules.revealRadius`.
    func withholdingTrack() -> Seed {
        var copy = self
        copy.track = .withheld
        copy.message = nil
        return copy
    }
}
