import SwiftUI
import CoreLocation

/// The tour's script, kept as state rather than scattered through views.
///
/// Every scene declares its own camera, copy and behaviour, so re-timing or
/// reordering the tour is an edit here — the same reason `OnboardingStep`
/// owns the funnel's shape.
@MainActor
@Observable
final class TourDirector {

    enum Scene: Int, CaseIterable, Identifiable {
        case plant
        case collect
        case garden
        case explore

        var id: Int { rawValue }
    }

    private(set) var scene: Scene = .plant
    /// True once the hero seed has been opened in the collect scene.
    private(set) var seedOpened = false
    /// The pulse that invites the tap, shown after a beat of inaction.
    private(set) var hintVisible = false
    /// Set when MapKit reports it can't load tiles — no network, usually.
    var mapUnavailable = false

    private var hintTask: Task<Void, Never>?

    var isLast: Bool { scene == Scene.allCases.last }

    // MARK: - Camera

    var cameraCenter: CLLocationCoordinate2D { TourFixtures.anchor }

    var cameraDistance: CLLocationDistance {
        switch scene {
        case .plant:   return 1750
        case .collect: return seedOpened ? 1000 : 900
        case .garden, .explore: return 780
        }
    }

    var cameraPitch: CGFloat {
        switch scene {
        case .plant:   return 60
        case .collect: return 52
        case .garden, .explore: return 52
        }
    }

    /// The centred hero marker belongs to the two street-level scenes; on the
    /// globe it would sit in the middle of the Atlantic.
    var showsHeroMarker: Bool { scene == .plant || scene == .collect }

    /// How far to lift the map so the seed clears the open sheet, as a
    /// fraction of the phone's height.
    var mapLift: CGFloat { seedOpened ? 0.17 : 0 }

    /// The opening orbit and the closing globe both spin. The middle scenes
    /// don't: once we're asking for a tap, a moving target would be hostile.
    func isOrbiting(reduceMotion: Bool) -> Bool {
        (scene == .plant || scene == .explore) && !reduceMotion
    }

    /// The map is only on screen for the two street-level scenes; the garden
    /// covers it and the globe replaces it.
    var showsMap: Bool { scene == .plant || scene == .collect }

    // MARK: - Copy

    var headline: TourCopy {
        switch scene {
        case .plant:
            return TourCopy(leading: "Plant", accented: "seeds", trailing: "around the world.")
        case .collect:
            // Before the tap the headline instructs; after it, it explains.
            return seedOpened
                ? TourCopy(leading: "Every", accented: "seed", trailing: "is someone's pick.")
                : TourCopy(leading: "Tap the", accented: "seed", trailing: "to see inside.")
        case .garden:
            return TourCopy(leading: "Your", accented: "garden", trailing: "keeps them all.")
        case .explore:
            return TourCopy(leading: "Your", accented: "meadow", trailing: "starts here.")
        }
    }

    // MARK: - Script

    func advance() {
        guard let next = Scene(rawValue: scene.rawValue + 1) else { return }
        withAnimation(Meadow.Motion.move(0.42)) {
            scene = next
            seedOpened = false
            hintVisible = false
        }
        if next == .collect { scheduleHint() }
    }

    /// Step back one scene. Paired with `advance()` so a swipe can go either
    /// way — a carousel that only moves forward feels broken to anyone who
    /// tries to re-read the previous card.
    func retreat() {
        guard let previous = Scene(rawValue: scene.rawValue - 1) else { return }
        hintTask?.cancel()
        withAnimation(Meadow.Motion.move(0.42)) {
            scene = previous
            seedOpened = false
            hintVisible = false
        }
    }

    var canRetreat: Bool { scene.rawValue > 0 }

    func openSeed() {
        guard scene == .collect, !seedOpened else { return }
        hintTask?.cancel()
        withAnimation(Meadow.Motion.enter(0.36)) {
            seedOpened = true
            hintVisible = false
        }
    }

    func reset() {
        hintTask?.cancel()
        scene = .plant
        seedOpened = false
        hintVisible = false
    }

    /// Pulse the marker, then open it half a second after the step arrives.
    ///
    /// The two sleeps are cumulative, so this is the whole budget: a beat for
    /// the pulse to register as a tap, then the sheet. Anything longer and the
    /// step reads as stalled rather than as a demonstration.
    private func scheduleHint() {
        hintTask?.cancel()
        hintTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard let self, !Task.isCancelled, !seedOpened else { return }
            withAnimation(Meadow.Motion.enter(0.18)) { self.hintVisible = true }

            try? await Task.sleep(for: .milliseconds(380))
            guard !Task.isCancelled, !self.seedOpened else { return }
            self.openSeed()
        }
    }
}

/// A line of tour copy: plain text either side of one accented word.
struct TourCopy {
    var leading: String
    var accented: String
    var trailing: String
}
