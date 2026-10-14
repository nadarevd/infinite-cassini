#if DEBUG
import CoreLocation
import SwiftUI

/// `MEADOW_AUTOPILOT=onboarding-v3`: plays the shell through every beat and
/// camera, with one step back, for screen recordings.
@MainActor
enum OnboardingV3Autopilot {
    /// High Park, standing in for "your location": far enough from Yonge and
    /// Bloor that the flight is seen to travel.
    static let user = CLLocationCoordinate2D(latitude: 43.6465, longitude: -79.4637)

    static func run(_ machine: Binding<OnboardingV3Machine>, director: OnboardingV3CameraDirector) async {
        guard Autopilot.scene == .onboardingV3 else { return }
        director.userCoordinate = user
        let beats: [(Double, (inout OnboardingV3Machine) -> Void)] = [
            (4.0, { $0.start(.tour) }),
            (4.5, { $0.advance() }),
            (3.0, { $0.advance() }),
            (2.5, { $0.advance() }),
            (2.5, { $0.back() }),
            (2.0, { $0.advance() }),
            (3.0, { $0.advance() }),
            (4.0, { $0.advance() }),
            (2.5, { $0.advance() }),
            (2.5, { $0.advance() }),
        ]
        for (wait, beat) in beats {
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled else { return }
            beat(&machine.wrappedValue)
            Autopilot.mark("v3-\(machine.wrappedValue.step)")
        }
    }
}
#endif
