#if DEBUG
import CoreLocation
import SwiftUI
import UIKit

/// What the account beat collects, held until the account is made.
struct OnboardingV3Draft: Equatable {
    var name = ""
    var handle = ""
    /// Once the handle is typed in, it stops tracking the name.
    var handleEdited = false
    var email = ""
    var password = ""
    var avatar: UIImage?
    var confirmedAge = AgeConfirmation.confirmedAt() != nil
    var acceptedTerms = false
    var attribution = SignupAttribution()
    /// "Use email instead" was tapped, so the form asks for credentials.
    var usesEmail = false
}

/// Beats 6 to 9: the plant, the account, notifications and landing. Owns the
/// work those beats do with the app; the rules it follows are the pure types
/// in `OnboardingV3Journey`.
@MainActor
@Observable
final class OnboardingV3Session {
    var planting = OnboardingV3Planting()
    var draft = OnboardingV3Draft()
    /// The planted beat on the guest's own seed, while it plays.
    private(set) var plantBeat: MarkerBeat?
    var failure: String?
    private(set) var isWorking = false
    /// Sign-up made the account but its email is not confirmed yet.
    private(set) var needsEmailConfirmation = false
    private(set) var availability: HandleAvailability?

    init() {
        // A seed held by an earlier run that never reached an account.
        if let held = OnboardingV3HeldSeed.load() { planting = .restoring(held) }
    }

    // MARK: - Beat 6

    /// The when-in-use prompt (never Always), then the first fix.
    func requestLocation(_ model: AppModel) async -> CLLocationCoordinate2D? {
        planting.ask()
        let location = model.location
        if location.authorizationStatus == .notDetermined { location.requestPermission() }
        let deadline = ContinuousClock.now + .seconds(60)
        while ContinuousClock.now < deadline {
            switch location.authorizationStatus {
            case .denied, .restricted:
                planting.deny()
                return nil
            case .authorizedWhenInUse, .authorizedAlways:
                if let here = location.currentCoordinate {
                    planting.locate(here)
                    return here
                }
            default: break
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
        // No fix in a minute: treat it as the waiting seed, not a dead end.
        planting.deny()
        return nil
    }

    /// One tick of a held press on "Hold to plant".
    func holdToPlant(seconds: Double, track: MusicTrack?, reduceMotion: Bool) -> Bool {
        guard planting.hold(seconds: seconds, track: track), let held = planting.held else { return false }
        held.save()
        let beat = MarkerBeat(kind: .planted, isReduced: reduceMotion)
        plantBeat = beat
        Task {
            try? await Task.sleep(for: .seconds(beat.duration + 0.1))
            if plantBeat?.id == beat.id { plantBeat = nil }
        }
        return true
    }

    // MARK: - Beat 7

    func prepareAccount(_ model: AppModel, hasAccount: Bool) {
        if availability == nil { availability = HandleAvailability(backend: model.backend) }
        if hasAccount, let profile = model.me, draft.name.isEmpty {
            draft.name = profile.displayName
            draft.handle = profile.handle
            draft.handleEdited = true
        }
        availability?.check(draft.handle)
    }

    func nameChanged() {
        guard !draft.handleEdited else { return }
        availability?.suggest(from: draft.name) { [weak self] handle in
            guard let self, !self.draft.handleEdited else { return }
            self.draft.handle = handle
        }
    }

    func handleChanged() {
        draft.handleEdited = true
        draft.handle = SignupIdentity.normalizedHandle(draft.handle)
        availability?.check(draft.handle)
    }

    func form(hasAccount: Bool) -> OnboardingV3AccountForm {
        OnboardingV3AccountForm(hasAccount: hasAccount, usesEmail: draft.usesEmail)
    }

    func canCreate(hasAccount: Bool) -> Bool {
        form(hasAccount: hasAccount).isComplete(.init(
            name: draft.name, handle: draft.handle,
            handleAllowed: (availability?.state ?? .empty).allowsSubmit,
            emailValid: EmailAddress.isValid(draft.email), passwordLength: draft.password.count,
            confirmedAge: draft.confirmedAge, acceptedTerms: draft.acceptedTerms))
    }

    /// Makes the account (for an email guest), writes the profile, then plants
    /// the held seed and records where they came from. True when the flow can
    /// go on.
    func createAccount(_ model: AppModel, hasAccount: Bool) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            if !hasAccount, let auth = model.auth, !auth.isSignedIn {
                let email = draft.email.trimmingCharacters(in: .whitespacesAndNewlines)
                let outcome = try await auth.signUp(email: email, password: draft.password,
                                                    displayName: SignupIdentity.cleanName(draft.name))
                model.logAccountCreated(method: "email", flow: .guided)
                if outcome == .needsVerification {
                    // No session until the address is confirmed: keep the
                    // answers for the first sign-in, as the old flow does.
                    // The held seed stays saved on the device.
                    PendingProfileDraft.save(email: email, handle: draft.handle,
                                             displayName: SignupIdentity.cleanName(draft.name),
                                             favoriteTrack: nil, provider: model.settings.provider,
                                             attribution: draft.attribution, avatar: draft.avatar, banner: nil)
                    needsEmailConfirmation = true
                    return false
                }
                await model.didSignIn()
            } else if model.me == nil {
                await model.reloadProfile()
            }
            try await saveProfile(model)
            AgeConfirmation.record()
            PendingProfileDraft.clear()
            let attribution = draft.attribution
            await OnboardingV3AfterAccount.run(
                held: planting.held ?? OnboardingV3HeldSeed.load(),
                // The sign-in may already have planted it (`didSignIn`).
                plant: { _ in await model.plantHeldSeed() != .failed },
                attribute: { await model.applySignupAttribution(attribution) })
            // A failed plant shows on the map as waiting, with a retry.
            return true
        } catch {
            failure = FriendlyError.message(for: error, context: .signUp)
            return false
        }
    }

    private func saveProfile(_ model: AppModel) async throws {
        guard var profile = model.me else { throw SaveError.noProfile }
        profile.handle = draft.handle
        profile.displayName = SignupIdentity.cleanName(draft.name)
        if let avatar = draft.avatar {
            guard let data = avatar.strippedJPEG(quality: 0.9) else { throw SaveError.photo }
            profile.avatarURL = try await model.media.store(data, kind: .avatar, for: profile.id)
        }
        try await model.saveOnboardingProfile(profile)
    }

    private enum SaveError: HumanReadableError {
        case noProfile, photo
        var errorDescription: String? {
            switch self {
            case .noProfile: "Your profile couldn't be loaded. Your details are still here; please try again."
            case .photo: "That photo couldn't be saved. Remove it, or try another."
            }
        }
    }

    /// From "confirm your email": back to the account beat to fix it.
    func startAgain() { needsEmailConfirmation = false }

    // MARK: - Beat 8

    /// The real permission prompt, push registration as the old flow does it,
    /// and, once allowed, a real example notification three seconds later.
    func allowNotifications(_ model: AppModel, exampleTrack: String?) async {
        let granted = await NotificationService.requestPermission()
        model.settings.notificationsEnabled = granted
        model.analytics.log(.notificationsResult, ["granted": .bool(granted), "surface": .string("onboarding_v3")])
        await model.refreshPushRegistration()
        if granted { NotificationService.notifyExample(trackTitle: exampleTrack) }
    }
}

extension OnboardingV3Planting {
    /// Back where an earlier run left a planted, unsent seed.
    static func restoring(_ held: OnboardingV3HeldSeed) -> Self {
        var planting = Self()
        planting.locate(held.coordinate)
        planting.hold(seconds: holdDuration, track: held.track)
        return planting
    }
}
#endif
