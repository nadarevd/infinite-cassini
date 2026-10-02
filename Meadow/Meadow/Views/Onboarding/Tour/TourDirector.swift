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

    /// True while the collect scene's seed panel is up.
    ///
    /// The scene is two beats now. It lands on the pin at rest, with the
    /// tour's own Next under it, and only opens the panel when asked — by Next
    /// or a tap on the pin. Rising with the camera, the panel arrived before
    /// anyone had seen what it was the panel *of*.
    private(set) var seedOpened = false


    var isLast: Bool { scene == Scene.allCases.last }

    // MARK: - Camera

    /// What the camera looks at.
    ///
    /// The opening scene orbits a point *beside* the seed rather than the seed
    /// itself. Centred on it, the seed sat perfectly still while the city
    /// turned around it, which reads as a marker stuck to the glass; offset, it
    /// swings through the frame like something planted in the ground.
    var cameraCenter: CLLocationCoordinate2D {
        scene == .plant ? TourFixtures.orbitCentre : TourFixtures.anchor
    }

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
            // One line for the whole scene. This used to swap the instant the
            // seed opened — half a second in — which was faster than anyone
            // could read either version.
            return TourCopy(leading: "Every", accented: "seed", trailing: "is a song left for you.")
        case .garden:
            return TourCopy(leading: "Your", accented: "garden", trailing: "keeps them all.")
        case .explore:
            return TourCopy(leading: "Your", accented: "meadow", trailing: "starts here.")
        }
    }

    // MARK: - Script

    /// Forward one beat. On the collect scene the pin comes before the panel,
    /// so the first step forward opens it rather than leaving the scene.
    func advance() {
        if scene == .collect && !seedOpened { openSeed(); return }
        guard let next = Scene(rawValue: scene.rawValue + 1) else { return }
        go(to: next)
    }

    /// Step back one scene. Paired with `advance()` so a swipe can go either
    /// way — a carousel that only moves forward feels broken to anyone who
    /// tries to re-read the previous card.
    ///
    /// With the panel up, back is the pin the panel came from, not the
    /// previous scene: the same two beats, walked in reverse.
    func retreat() {
        if scene == .collect && seedOpened { closeSeed(); return }
        guard let previous = Scene(rawValue: scene.rawValue - 1) else { return }
        go(to: previous)
    }

    /// The one way scenes change, whether from the button, a swipe, or a tap on
    /// the dots. Landing on the collect scene always replays its demonstration,
    /// including on the way back, so a step never sits there half-played.
    func go(to next: Scene) {
        guard next != scene else { return }
        withAnimation(move) {
            scene = next
            // Every arrival is at the first beat, the collect scene included —
            // the panel waits to be asked for. See `seedOpened`.
            seedOpened = false
        }
    }

    /// The collect scene's second beat: the panel rises and the camera eases
    /// back a little to keep the pin clear above it.
    func openSeed() {
        guard scene == .collect, !seedOpened else { return }
        withAnimation(move) { seedOpened = true }
    }

    /// Back to the pin at rest.
    func closeSeed() {
        guard seedOpened else { return }
        withAnimation(move) { seedOpened = false }
    }

    var canRetreat: Bool { scene.rawValue > 0 }

    /// Every step is a full-screen crossfade now that there is no device to
    /// grow out of, so one curve covers all of them.
    private var move: Animation { Meadow.Motion.move(0.5) }


    func reset() {
        scene = .plant
        seedOpened = false
    }

}

/// A line of tour copy: plain text either side of one accented word.
struct TourCopy {
    var leading: String
    var accented: String
    var trailing: String
}
