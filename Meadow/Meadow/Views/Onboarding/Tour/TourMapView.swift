import SwiftUI
import MapKit

/// Where the planted seed currently sits on screen.
///
/// Written by the map on every frame and read only by the marker, so the rest
/// of the tour does not rebuild at the map's frame rate.
@MainActor
@Observable
final class TourSeedAnchor {
    var point: CGPoint?
}

/// The live map the tour runs on.
///
/// Every value the camera and its chrome can take has a *current* and a
/// *target*, and the display link walks one toward the other. MapKit has no
/// interpolator that survives a continuous heading sweep, and — more to the
/// point — anything assigned outright lands as a jump: a centre that moves
/// 60 metres between steps reads as the map flinching backwards, and layout
/// margins that grow when a sheet arrives re-centre the whole view at once.
struct TourMapView: UIViewRepresentable {
    var center: CLLocationCoordinate2D
    /// The seed to keep pinned to the ground, and where to publish its position.
    var seedCoordinate: CLLocationCoordinate2D
    var seedAnchor: TourSeedAnchor
    var distance: CLLocationDistance
    var pitch: CGFloat
    /// What the tour's own chrome covers.
    ///
    /// MapKit centres the camera on the middle of this inset region, not the
    /// middle of the view, and keeps Apple's required attribution inside it.
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0
    var isOrbiting: Bool
    /// Degrees per second at full speed. The turn eases in and out of it.
    var speed: Double = 9

    func makeUIView(context: Context) -> MKMapView {
        // Born at roughly the size it will be laid out at. SwiftUI hands a
        // representable a zero frame for its first passes, and a map that
        // starts at zero waits for layout before it fetches anything — which
        // is the dark beat between the welcome screen and the city.
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 420, height: 920))

        let configuration = MKStandardMapConfiguration(elevationStyle: .realistic,
                                                       emphasisStyle: .default)
        // The tour is about seeds, not restaurants.
        configuration.pointOfInterestFilter = .excludingAll
        map.preferredConfiguration = configuration

        // Entirely presentational: gestures would fight the scripted camera.
        map.isUserInteractionEnabled = false
        map.showsCompass = false
        map.showsScale = false
        map.showsUserLocation = false
        // Otherwise the map adds its own safe-area inset on top of the margins
        // below and the attribution floats far above where it was asked to sit.
        map.insetsLayoutMarginsFromSafeArea = false

        context.coordinator.attach(to: map)
        context.coordinator.receive(self, immediately: true)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.receive(self, immediately: false)
    }

    static func dismantleUIView(_ map: MKMapView, coordinator: Coordinator) {
        // MapKit will happily keep rendering off-screen; stop the clock.
        coordinator.stop()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    @MainActor
    final class Coordinator {
        private weak var map: MKMapView?
        private var link: CADisplayLink?
        private var lastTick: CFTimeInterval = 0

        private var speed: Double = 9
        private var isOrbiting = true
        private var seedCoordinate = CLLocationCoordinate2D()
        private var seedAnchor: TourSeedAnchor?

        // Current, then target.
        private var heading: CLLocationDirection = 20
        private var spin: Double = 0
        private var centre = CLLocationCoordinate2D()
        private var targetCentre = CLLocationCoordinate2D()
        private var distance: CLLocationDistance = 1750
        private var targetDistance: CLLocationDistance = 1750
        private var pitch: CGFloat = 60
        private var targetPitch: CGFloat = 60
        private var margins = UIEdgeInsets()
        private var targetMargins = UIEdgeInsets()

        func attach(to map: MKMapView) {
            self.map = map
            startIfNeeded()
        }

        func receive(_ view: TourMapView, immediately: Bool) {
            speed = view.speed
            isOrbiting = view.isOrbiting
            seedCoordinate = view.seedCoordinate
            seedAnchor = view.seedAnchor

            targetCentre = view.center
            targetDistance = view.distance
            targetPitch = view.pitch
            targetMargins = UIEdgeInsets(top: view.topInset, left: 20,
                                         bottom: view.bottomInset + 8, right: 0)

            if immediately {
                centre = targetCentre
                distance = targetDistance
                pitch = targetPitch
                margins = targetMargins
                spin = isOrbiting ? speed : 0
                render()
            }
            startIfNeeded()
        }

        private func startIfNeeded() {
            guard link == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(tick))
            // 30fps is indistinguishable for a slow turn and halves the cost of
            // rebuilding the camera every frame.
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
            link.add(to: .main, forMode: .common)
            self.link = link
            lastTick = CACurrentMediaTime()
        }

        func stop() {
            link?.invalidate()
            link = nil
        }

        @objc private func tick() {
            let now = CACurrentMediaTime()
            let delta = min(now - lastTick, 1.0 / 20.0)
            lastTick = now

            // Frame-rate independent exponential ease. Everything below shares
            // it, so a step that stops the turn, slides the centre, zooms in and
            // makes room for a sheet arrives as one movement.
            let factor = 1 - pow(0.01, delta)

            // The turn eases to a stop rather than being cut, which is the
            // difference between the city settling and the map hitting a wall.
            spin += ((isOrbiting ? speed : 0) - spin) * factor
            heading = (heading + spin * delta).truncatingRemainder(dividingBy: 360)

            centre.latitude += (targetCentre.latitude - centre.latitude) * factor
            centre.longitude += (targetCentre.longitude - centre.longitude) * factor
            // Distance eases in log space, so a zoom reads at a constant rate
            // rather than spending every frame in the last percent of its range.
            distance = exp(log(distance) + (log(targetDistance) - log(distance)) * factor)
            pitch += (targetPitch - pitch) * factor
            margins.top += (targetMargins.top - margins.top) * factor
            margins.bottom += (targetMargins.bottom - margins.bottom) * factor

            render()

            // Nothing left to move: stop burning frames until something changes.
            if !isOrbiting && spin < 0.05 && settled { stop() }
        }

        private var settled: Bool {
            abs(log(targetDistance / distance)) < 0.001
                && abs(targetPitch - pitch) < 0.1
                && abs(targetMargins.top - margins.top) < 0.5
                && abs(targetMargins.bottom - margins.bottom) < 0.5
                && abs(targetCentre.latitude - centre.latitude) < 1e-7
                && abs(targetCentre.longitude - centre.longitude) < 1e-7
        }

        private func render() {
            guard let map else { return }

            // Assigning margins lays the map out, so only when they have
            // actually moved a point.
            if abs(map.layoutMargins.bottom - margins.bottom) > 0.5
                || abs(map.layoutMargins.top - margins.top) > 0.5 {
                map.layoutMargins = margins
            }

            map.camera = MKMapCamera(lookingAtCenter: centre,
                                     fromDistance: distance,
                                     pitch: pitch,
                                     heading: heading)
            // Published after the camera moves, so the marker is placed against
            // the frame the viewer is actually looking at.
            seedAnchor?.point = map.convert(seedCoordinate, toPointTo: map)
        }
    }
}
