import Foundation
import UIKit

// The activation funnel's analytics (041): the plant flow and account
// creation. Events only; the rules for what is sent live in `Analytics`.
extension AppModel {
    var isFirstPlant: Bool {
        PlantFlowVisit.isFirstPlant(profileCount: me?.seedsPlanted, plantedInGarden: plantedSeeds.count)
    }

    /// The song search (or the player's plant sheet) opened.
    func plantFlowOpened(surface: String) {
        let visit = PlantFlowVisit(surface: surface, isFirstPlant: isFirstPlant)
        plantFlow = visit
        analytics.log(.plantOpened, visit.props)
    }

    /// The sheet closed, planted or not.
    func plantFlowClosed() {
        guard let visit = plantFlow else { return }
        plantFlow = nil
        if !visit.planted { analytics.log(.plantAbandoned, visit.props) }
    }

    /// A seed went in the ground. `wasFirst` is read before the plant.
    func logPlanted(wasFirst: Bool, announce: Bool) {
        // Outside a plant sheet, a quiet plant is auto-plant's and an
        // announced one is onboarding v3's held seed.
        let surface = plantFlow?.surface ?? (announce ? "onboarding" : "auto")
        plantFlow?.planted = true
        analytics.log(.plantSucceeded, ["surface": .string(surface), "first": .bool(wasFirst)])
    }

    /// One quiet toast when TestFlight has a newer build (`UpdateNudge`), on
    /// a TestFlight install only.
    /// Silent on any failure: it is a courtesy, not a gate.
    func nudgeIfOutdated() async {
        // Never in a paid-launch build: App Review installs are sandbox too.
        guard !BetaMode.paidLaunch else { return }
        // TestFlight builds only: never an App Store install.
        guard await UpdateNudge.isTestFlightInstall() else { return }
        guard let latest = try? await backend.latestAppVersion() else { return }
        let current = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
        let defaults = UserDefaults.standard
        guard UpdateNudge.shouldShow(current: current, latest: latest,
                                     lastShown: defaults.object(forKey: UpdateNudge.lastShownKey) as? Date)
        else { return }
        defaults.set(Date.now, forKey: UpdateNudge.lastShownKey)
        toasts.show("A newer Meadow is ready in TestFlight.", symbol: "arrow.down.circle",
                    action: .init(title: "Update") { UIApplication.shared.open(UpdateNudge.testFlightURL) })
    }

    /// `method` is `email` or `apple`.
    func logAccountCreated(method: String, flow: OnboardingFunnel.Flow) {
        analytics.userID = auth?.userID
        analytics.log(.accountCreated, ["method": .string(method), "flow": .string(flow.rawValue)])
    }
}
