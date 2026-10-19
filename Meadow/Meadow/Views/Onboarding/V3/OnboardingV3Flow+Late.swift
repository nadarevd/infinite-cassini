#if DEBUG
import CoreLocation
import SwiftUI

/// Beats 6 to 9 of `OnboardingV3Flow`: plant, account, notifications, land.
extension OnboardingV3Flow {
    @ViewBuilder func lateStage(_ step: OnboardingV3Step) -> some View {
        VStack(spacing: Meadow.Space.m) {
            switch step {
            case .plant:
                if !session.planting.isPlanted && !session.planting.isMovingPin { mySeed(scale: 1.3) }
                OnboardingV3PlantPanel(planting: session.planting, track: demo.chosenTrack,
                                       onMovePin: { session.planting.startMovingPin() },
                                       onPinPlaced: { session.planting.finishMovingPin() })
            case .notifications:
                // The planted seed is already on the map behind; a second
                // copy floating over it read as two seeds.
                EmptyView()
            default:
                OnboardingV3LandPanel()
            }
        }
    }

    /// Beat 7 fills the screen: the form scrolls, and "Create account" is
    /// pinned under it, above the keyboard when it is up.
    var accountScreen: some View {
        OnboardingV3AccountPanel(session: session, hasAccount: machine.hasAccount, onApple: appleFinished) {
            OnboardingV3MySeed(track: demo.chosenTrack).matchedGeometryEffect(id: "mine", in: thread)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            lateCallToAction(.account)
                .padding(.horizontal, Meadow.margin)
                .padding(.vertical, Meadow.Space.s)
                .background(.bar)
        }
    }

    private func mySeed(scale: CGFloat) -> some View {
        OnboardingV3MySeed(track: demo.chosenTrack)
            .matchedGeometryEffect(id: "mine", in: thread)
            .scaleEffect(scale)
            .padding(.bottom, Meadow.Space.l)
    }

    @ViewBuilder func lateCallToAction(_ step: OnboardingV3Step) -> some View {
        let planting = session.planting
        switch step {
        case .plant where planting.location == .unasked:
            OnboardingV3CTA(title: "Use my location") { Task { await locate() } }
        case .plant where planting.location == .asking:
            OnboardingV3CTA(title: "Use my location", isLoading: true) {}
        case .plant where planting.canPlant && demo.chosenTrack != nil:
            OnboardingV3CTA(title: "Plant here") { plantHere() }
        case .account:
            OnboardingV3CTA(title: machine.hasAccount ? "Continue" : "Create account",
                            isLoading: session.isWorking,
                            isEnabled: session.canCreate(hasAccount: machine.hasAccount)) {
                Task { await createAccount() }
            }
        case .notifications:
            VStack(spacing: Meadow.Space.xs) {
                OnboardingV3CTA(title: step.callToAction) {
                    Task {
                        await session.allowNotifications(model, exampleTrack: demo.chosenTrack?.title)
                        machine.advance()
                    }
                }
                Button("Not now") {
                    model.analytics.log(.notificationsResult, ["choice": .string("not_now"),
                                                               "surface": .string("onboarding_v3")])
                    machine.advance()
                }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Meadow.link).frame(height: 40)
            }
        case .land:
            OnboardingV3CTA(title: step.callToAction) { finish() }
        default:
            OnboardingV3CTA(title: "Continue") { machine.advance() }
        }
    }

    func lateMoved(to step: OnboardingV3Step) {
        if model.player.nowPlaying != nil, step >= .account { model.player.stop() }
        // The camera goes to where they stand: the planted spot, else the fix
        // already in hand. Only with neither does it pull back over the city
        // (it used to do that whenever "Use my location" had not been tapped
        // yet, so a phone at Yonge and Gerrard saw City Hall).
        if director.userCoordinate == nil {
            director.userCoordinate = session.planting.spot ?? model.location.currentCoordinate
        }
        director.go(to: director.userCoordinate == nil ? .city : step.shot, reduceMotion: reduceMotion)
        // Already allowed: no prompt to wait for, so take the fix now.
        let status = model.location.authorizationStatus
        if step == .plant, session.planting.location == .unasked,
           status == .authorizedWhenInUse || status == .authorizedAlways {
            Task { await locate() }
        }
    }

    /// The when-in-use prompt, then a flight to where they stand once its
    /// tiles are in.
    func locate() async {
        guard let here = await session.requestLocation(model) else { return }
        director.userCoordinate = here
        await OnboardingV3CameraDirector.warm([OnboardingV3Shot.user(here).pose], size: CGSize(width: 402, height: 874))
        director.go(to: .user, reduceMotion: reduceMotion)
    }

    /// "Plant here": one tap, then the real Planted beat on the map.
    func plantHere() {
        _ = session.holdToPlant(seconds: OnboardingV3Planting.holdDuration, track: demo.chosenTrack,
                                reduceMotion: reduceMotion)
    }

    func createAccount() async {
        if await session.createAccount(model, hasAccount: machine.hasAccount) {
            machine.accountMade()
            machine.advance()
        }
    }

    /// Apple, from the welcome, the account beat or the log-in page. A
    /// returning planter goes straight in, as in the old flow; a new account
    /// carries on with only what Apple did not give.
    func appleFinished() {
        // `AppleSignInButton` awaits `didSignIn`, so `me` is this account's.
        // Without this, Apple on the welcome sent returning planters on the tour.
        guard case .onboarding = model.gateSignedInAccount() else { return }
        showsLogIn = false
        model.logAccountCreated(method: "apple", flow: .guided)
        if machine.step == .welcome {
            machine.start(.apple)
        } else {
            machine.accountMade()
        }
        session.prepareAccount(model, hasAccount: true)
    }

    /// Into the app: the same completion as the old flow, so the main app
    /// starts normally on the map.
    func finish() {
        machine.finish()
        model.player.stop()
        // The map should open on their seed alone: the compass was taught on
        // the walk, and the Apple Music card can wait for the next launch.
        SeedCompassIntro.markShown(for: model.me?.id)
        AppleMusicPrompt.deferToNextLaunch()
        withAnimation(.easeInOut(duration: 0.6)) { model.finishOnboarding() }
    }

    #if DEBUG
    /// The autopilot's beats 6 to 9, on the demo world: location is granted
    /// to the simulator beforehand; the account is the mock's.
    func autopilotLateBeats(_ wait: (Double) async -> Void) async {
        machine.advance()
        await wait(2)
        await locate()
        await wait(4)
        plantHere()
        await wait(3)
        machine.advance()
        await wait(1.5)
        session.draft.usesEmail = true
        session.draft.email = "mia@example.com"
        session.draft.password = "wandering"
        session.draft.name = "Mia Rivera"
        session.nameChanged()
        session.draft.confirmedAge = true
        session.draft.acceptedTerms = true
        await wait(3)
        await createAccount()
        await wait(3.5)
        machine.advance()
        await wait(7)
        finish()
    }
    #endif
}
#endif
