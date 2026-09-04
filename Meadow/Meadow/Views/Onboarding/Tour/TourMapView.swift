import SwiftUI
import MapKit

/// A live 3D map that orbits a fixed point, for use inside the tour's phone.
///
/// Driven by a `CADisplayLink` rather than an animation: MapKit's camera has no
/// interpolator that survives a continuous 360° heading sweep, so the heading is
/// advanced by hand each frame and the camera assigned directly. Distance and
/// pitch ease toward their targets on the same tick, which is what makes the
/// step-2 zoom smooth without a second animation system.
struct TourMapView: UIViewRepresentable {
    var center: CLLocationCoordinate2D
    var distance: CLLocationDistance
    var pitch: CGFloat
    var isOrbiting: Bool
    /// Degrees per second while orbiting.
    var speed: Double = 9
    var onFailure: () -> Void
    /// Fires the first time MapKit has drawn something real.
    var onReady: () -> Void = {}

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator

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
        // Apple's attribution is required and must stay legible — lift it clear
        // of the rounded bezel rather than letting the corner clip it.
        map.layoutMargins = UIEdgeInsets(top: 0, left: 14, bottom: 8, right: 0)

        context.coordinator.attach(to: map)
        context.coordinator.apply(center: center, distance: distance,
                                  pitch: pitch, immediately: true)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onFailure = onFailure
        context.coordinator.onReady = onReady
        context.coordinator.speed = speed
        context.coordinator.isOrbiting = isOrbiting
        context.coordinator.apply(center: center, distance: distance,
                                  pitch: pitch, immediately: false)
    }

    static func dismantleUIView(_ map: MKMapView, coordinator: Coordinator) {
        // MapKit will happily keep rendering off-screen; stop the clock.
        coordinator.stop()
        map.delegate = nil
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFailure: onFailure, onReady: onReady) }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        var onFailure: () -> Void
        var onReady: () -> Void
        var speed: Double = 9
        private var hasReported = false
        var isOrbiting = true {
            didSet { if isOrbiting { startIfNeeded() } }
        }

        private weak var map: MKMapView?
        private var link: CADisplayLink?
        private var heading: CLLocationDirection = 20
        private var center = CLLocationCoordinate2D()
        private var distance: CLLocationDistance = 600
        private var targetDistance: CLLocationDistance = 600
        private var pitch: CGFloat = 55
        private var targetPitch: CGFloat = 55
        private var lastTick: CFTimeInterval = 0

        init(onFailure: @escaping () -> Void, onReady: @escaping () -> Void) {
            self.onFailure = onFailure
            self.onReady = onReady
        }

        func attach(to map: MKMapView) {
            self.map = map
            startIfNeeded()
        }

        func apply(center: CLLocationCoordinate2D,
                   distance: CLLocationDistance,
                   pitch: CGFloat,
                   immediately: Bool) {
            self.center = center
            targetDistance = distance
            targetPitch = pitch
            if immediately {
                self.distance = distance
                self.pitch = pitch
                render()
            }
            startIfNeeded()
        }

        private func startIfNeeded() {
            guard link == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(tick))
            // 30fps is indistinguishable for a slow orbit and halves the cost
            // of rebuilding the camera every frame.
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

            if isOrbiting {
                heading = (heading + speed * delta).truncatingRemainder(dividingBy: 360)
            }

            // Exponential ease toward the targets — frame-rate independent, and
            // it settles rather than snapping when the scene changes.
            let factor = 1 - pow(0.001, delta)
            // Distance eases in log space. The closing scene pulls back from
            // 780m to 20,000km; eased linearly that range is spent almost
            // entirely in the last percent and reads as a snap to orbit.
            distance = exp(log(distance) + (log(targetDistance) - log(distance)) * factor)
            pitch += (targetPitch - pitch) * factor

            render()

            // Nothing left to move: stop burning frames until something changes.
            let settled = abs(log(targetDistance / distance)) < 0.001
                && abs(targetPitch - pitch) < 0.1
            if !isOrbiting && settled { stop() }
        }

        private func render() {
            guard let map else { return }
            map.camera = MKMapCamera(lookingAtCenter: center,
                                     fromDistance: distance,
                                     pitch: pitch,
                                     heading: heading)
        }

        nonisolated func mapViewDidFailLoadingMap(_ mapView: MKMapView, withError error: Error) {
            Task { @MainActor in self.onFailure() }
        }

        nonisolated func mapViewDidFinishRenderingMap(_ mapView: MKMapView, fullyRendered: Bool) {
            Task { @MainActor in
                guard !self.hasReported else { return }
                self.hasReported = true
                self.onReady()
            }
        }
    }
}

