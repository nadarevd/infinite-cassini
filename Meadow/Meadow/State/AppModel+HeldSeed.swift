#if DEBUG
import Foundation

// Onboarding v3 plants as a guest: the seed is held on the device until there
// is an account to plant it as (`OnboardingV3HeldSeed`).
extension AppModel {
    enum HeldSeedOutcome: Equatable { case nothingHeld, planted, failed }

    /// Plants the held seed where it was held, if there is one and an
    /// account. On failure it stays held and shows on the map as waiting.
    @discardableResult
    func plantHeldSeed(_ defaults: UserDefaults = .standard) async -> HeldSeedOutcome {
        guard me != nil, let held = OnboardingV3HeldSeed.load(defaults) else {
            heldSeed = nil
            return .nothingHeld
        }
        switch await plantSeed(track: held.track, message: nil, at: held.coordinate) {
        case .planted:
            OnboardingV3HeldSeed.clear(defaults)
            heldSeed = nil
            return .planted
        case .failed(let reason):
            heldSeed = held
            toasts.error(reason)
            return .failed
        }
    }
}
#endif
