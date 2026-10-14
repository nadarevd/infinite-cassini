import MapKit
import SwiftUI

/// The world behind every beat: the fisheye sky, and one long-lived map seen
/// through it. Only the foreground changes between beats; this view is never
/// rebuilt, so the map never reloads and the camera never cuts.
///
/// On the welcome the map is a globe held in a disc of the sky. From the fly-in
/// on, the disc opens to the whole screen and the sky stays as a band at the
/// top, fading into the map.
struct OnboardingV3World: View {
    var director: OnboardingV3CameraDirector
    var showsGlobe: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let disc = size.width * 0.92
            ZStack {
                FisheyeSkyView()
                map
                    .offset(y: showsGlobe ? -size.height * 0.12 : 0)
                    .mask {
                        ZStack {
                            Circle()
                                .fill(RadialGradient(colors: [.black, .black, .clear],
                                                     center: .center, startRadius: 0, endRadius: disc / 2))
                                .frame(width: disc, height: disc)
                                .scaleEffect(showsGlobe ? 1 : 5)
                                .offset(y: showsGlobe ? -size.height * 0.12 : 0)
                        }
                        .frame(width: size.width, height: size.height)
                        .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                     .init(color: .black, location: showsGlobe ? 0 : 0.26)],
                                             startPoint: .top, endPoint: .bottom))
                    }
                    .ignoresSafeArea()
                // The Reduce Motion cut happens behind this, a sky-coloured fade.
                Meadow.paper
                    .opacity(director.isVeiled ? 1 : 0)
                    .animation(.easeInOut(duration: OnboardingV3Flight.crossfadeDuration / 2), value: director.isVeiled)
                    .allowsHitTesting(false)
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.3) : .smooth(duration: 1.1), value: showsGlobe)
        }
        .ignoresSafeArea()
    }

    private var map: some View {
        @Bindable var director = director
        return Map(position: $director.position, interactionModes: []) {
            ForEach(Array(TourFixtures.worldCities.prefix(12).enumerated()), id: \.offset) { index, city in
                Annotation("", coordinate: city, anchor: .bottom) {
                    OnboardingV3Seed(cover: TourFixtures.globeCovers[index % TourFixtures.globeCovers.count])
                        .scaleEffect(0.55, anchor: .bottom)
                }
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .mapCameraKeyframeAnimator(trigger: director.flightID) { initial in
            let start = OnboardingV3Pose(initial)
            let flight = director.flight ?? .init(style: .crossfade, duration: 0.01, waypoints: [], end: start)
            let poses = flight.style == .fly ? flight.samples(from: start) : [start]
            let step = flight.duration / Double(poses.count)
            KeyframeTrack(\MapCamera.centerCoordinate) {
                for pose in poses { LinearKeyframe(pose.coordinate, duration: step) }
            }
            KeyframeTrack(\MapCamera.distance) {
                for pose in poses { LinearKeyframe(pose.distance, duration: step) }
            }
            KeyframeTrack(\MapCamera.pitch) {
                for pose in poses { LinearKeyframe(pose.pitch, duration: step) }
            }
            KeyframeTrack(\MapCamera.heading) {
                for pose in poses { LinearKeyframe(pose.heading, duration: step) }
            }
        }
        .task(id: director.flightID) {
            guard let flight = director.flight, flight.style == .fly else { return }
            let id = director.flightID
            try? await Task.sleep(for: .seconds(flight.duration + 0.05))
            director.land(id)
        }
    }
}

/// The demo seed: the real marker with a tour cover.
struct OnboardingV3Seed: View {
    var cover: String

    var body: some View {
        MarkerView(skin: .matte, shape: .circle, state: MarkerState(), isSelected: false) {
            Image(cover).resizable().scaledToFill()
        }
    }
}
