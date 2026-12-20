import UserNotifications
import Foundation
import UIKit

/// Auto-plant: the Music app's song is planted where you hear it. The rules
/// are `AutoPlantRule`; this is only where they meet the app.
extension AppModel {

    /// Whether this account may use auto-plant. The server's word on the
    /// account as well as `isPremium` (server membership or StoreKit), since
    /// every account made before paid launch is premium on the server (026,
    /// 038: `meadow_paid_launch_date()`, unset until the owner names the day).
    var canAutoPlant: Bool {
        #if DEBUG
        if settings.devPremiumOverride { return true }
        #endif
        // After paid launch everyone may, in the foreground: the free 3 a
        // week are the server's to count.
        return BetaMode.paidLaunch || isPremium || me?.isPremium == true
    }

    /// Background auto-plant is Meadow+, and its own switch.
    var plantsInBackground: Bool {
        settings.backgroundAutoPlant && (isPremium || (!BetaMode.paidLaunch && me?.isPremium == true))
    }

    /// The settings switch. Turning it on turns the Music app integration on
    /// too, asking for permission, because auto-plant has nothing to read
    /// without it. Stays off if that is refused.
    func setAutoPlant(_ enabled: Bool) async {
        guard enabled else { settings.autoPlant = false; return }
        guard canAutoPlant else { return }
        if !settings.showsAppleMusic { await setShowsAppleMusic(true) }
        settings.autoPlant = settings.showsAppleMusic
        // Every plant sends a receipt; outside the app that is a notification.
        if settings.autoPlant {
            // When this is the first time iOS asks, a yes here is the person's
            // answer about Meadow's notifications as a whole. It used to leave
            // Meadow's own switch off, so the phone was never registered and
            // comments, likes and pickups were silently dropped by the server.
            // An answer given earlier, in onboarding or Settings, is left alone.
            let center = UNUserNotificationCenter.current()
            let undecided = await center.notificationSettings().authorizationStatus == .notDetermined
            let granted = await NotificationService.requestPermission()
            if undecided, granted {
                settings.notificationsEnabled = true
                await refreshPushRegistration()
            }
        }
        requestAlwaysForBackgroundAutoPlant()
    }

    /// The foreground timer runs while the setting is on and the Music app is
    /// being watched. Premium and foreground are checked on each tick, since
    /// the profile loads after this first runs.
    func syncAutoPlantTimer() {
        syncBackgroundAutoPlant()
        guard settings.autoPlant else { autoPlanter.stopTicking(); return }
        autoPlanter.startTicking { [weak self] in
            Task { await self?.evaluateAutoPlant(.musicOrTimer) }
        }
    }

    /// The inputs to `AutoPlantRule.BackgroundWatch`, read now.
    var backgroundWatch: AutoPlantRule.BackgroundWatch {
        AutoPlantRule.BackgroundWatch(autoPlant: settings.autoPlant && settings.showsAppleMusic,
                                      musicAuthorized: SystemMusicNowPlaying.isAuthorized,
                                      plantsInBackground: plantsInBackground,
                                      authorizedAlways: location.knownAuthorization == .authorizedAlways,
                                      hasHome: settings.autoPlantHome != nil,
                                      backgroundPlantsToday: autoPlanter.backgroundPlants())
    }

    /// Holds or releases background location for auto-plant to match the
    /// rule. Run whenever an input may have changed, and as Meadow leaves the
    /// screen, so turning the switch off, losing Meadow+ or "Always", or
    /// reaching the day's cap stops it.
    func syncBackgroundAutoPlant() {
        if backgroundWatch.holdsLocation {
            location.beginBackgroundSession(.autoPlant)
        } else if location.isInBackgroundSession(for: .autoPlant) {
            location.endBackgroundSession(.autoPlant)
        }
    }

    /// Background auto-plant needs "Always". iOS offers the upgrade only
    /// from "While Using", and only once; otherwise this asks nothing.
    func requestAlwaysForBackgroundAutoPlant() {
        guard settings.autoPlant, plantsInBackground,
              location.knownAuthorization == .authorizedWhenInUse else { return }
        location.requestAlwaysPermission()
    }

    func evaluateAutoPlant(_ trigger: AutoPlantRule.Trigger) async {
        let foreground = UIApplication.shared.applicationState == .active
        var listening = await systemMusic.listening()
        // In the background the timer keeps ticking only while location keeps
        // Meadow awake; it reads the Music app straight from the system player
        // (no notifications arrive there) and asks for a precise fix only
        // while a song plays.
        if !foreground { location.setMusicPlaying(listening?.isPlaying == true) }
        var conditions = AutoPlantRule.Conditions(enabled: settings.autoPlant && settings.showsAppleMusic,
                                                  showsAppleMusic: systemMusic.isRunning,
                                                  isPremium: canAutoPlant, isForeground: foreground,
                                                  hasBackgroundLocation: location.isInBackgroundSession,
                                                  plantsInBackground: plantsInBackground,
                                                  backgroundPlantsToday: autoPlanter.backgroundPlants())
        #if DEBUG
        if let simulated = autoPlanter.simulatedListening {
            listening = simulated()
            conditions.enabled = true
            conditions.showsAppleMusic = true
        }
        let diagnostics = AutoPlantDiagnostics.shared
        diagnostics.music(title: listening?.title, artist: listening?.artist,
                          playing: listening?.isPlaying == true, elapsed: listening?.elapsed)
        diagnostics.gate(conditions.allow(trigger)
            ? "gate open (\(foreground ? "foreground" : "background"))"
            : "gate closed: enabled=\(conditions.enabled) music=\(conditions.showsAppleMusic)"
              + " premium=\(conditions.isPremium) foreground=\(foreground)"
              + " bgLocation=\(conditions.hasBackgroundLocation) bgSwitch=\(conditions.plantsInBackground)"
              + " today=\(conditions.backgroundPlantsToday)/\(AutoPlantRule.backgroundDailyCap)"
              + (conditions.backgroundPlantsToday >= AutoPlantRule.backgroundDailyCap ? " (DAILY CAP REACHED)" : "")
              + " musicAuth=\(SystemMusicNowPlaying.isAuthorized) trigger=\(trigger)")
        #endif
        guard conditions.allow(trigger) else { return }
        let surroundings = AutoPlantRule.Surroundings(location: location.actionableCoordinate,
                                                      plantings: plantedSeeds, home: settings.autoPlantHome)
        let decision = await autoPlanter.evaluate(listening, in: surroundings) { [weak self] song in
            await self?.autoPlant(song, inBackground: !foreground)
        }
        #if DEBUG
        autoPlanter.logIfChanged(decision, storeID: listening?.storeID)
        if let decision { diagnostics.decision(decision, song: listening.map { "\($0.title) / \($0.artist)" }) }
        else if listening != nil { diagnostics.busy() }
        #endif
    }

    /// Through `plantSeed`, the manual plant's own path, so the same location
    /// and allowance checks apply. Quiet when that refused or failed.
    private func autoPlant(_ song: AutoPlantRule.Listening, inBackground: Bool) async {
        guard let storeID = song.storeID else {
            #if DEBUG
            AutoPlantDiagnostics.shared.record(.plant, "no store ID for \(song.title); cannot plant")
            #endif
            return
        }
        let track = await systemMusic.plantableTrack(storeID: storeID, for: song)
        // Quiet: the receipt below replaces the generic planted toast.
        let outcome = await plantSeed(track: track, message: nil, announce: false, auto: true)
        #if DEBUG
        AutoPlantDiagnostics.shared.record(.plant, outcome == .planted
            ? "PLANTED \(song.title) / \(song.artist) background=\(inBackground)"
            : "plant failed: \(outcome)")
        #endif
        guard outcome == .planted else { return }
        if inBackground {
            autoPlanter.countBackgroundPlant()
            #if DEBUG
            AutoPlantDiagnostics.shared.record(.plant, "background plants today: "
                + "\(autoPlanter.backgroundPlants())/\(AutoPlantRule.backgroundDailyCap)")
            #endif
            // The twentieth releases background location until tomorrow.
            syncBackgroundAutoPlant()
        }
        let seed = plantedSeeds.first { $0.track.providerTrackID == storeID }
        announceAutoPlant(AutoPlanter.Planted(seedID: seed?.id, title: song.title, artist: song.artist,
                                              inBackground: inBackground))
    }

    /// Undo for one auto-plant. True when the seed is gone; otherwise a toast
    /// says why and the seed stays planted.
    @discardableResult
    func undoAutoPlant(_ planted: AutoPlanter.Planted) async -> Bool {
        guard let seedID = planted.seedID else {
            toasts.error(AutoPlantUndo.failureMessage(for: BackendError.notFound))
            return false
        }
        do {
            try await backend.unplantSeed(id: seedID)
            forgetPlantedSeed(seedID)
            AutoPlantNotifications.recordUndo(seedID: seedID)
            return true
        } catch {
            toasts.error(AutoPlantUndo.failureMessage(for: error))
            return false
        }
    }

    #if DEBUG
    /// `MEADOW_SCREEN=settings|settings-bottom|settings-invite|zone` opens Settings
    /// (and the invite sheet or the no-plant zone) from Profile, `signup-<step>`
    /// starts the onboarding scene on that step, `garden` opens the Garden, and `MEADOW_TOAST=autoplant|cover|first|denied` raises
    /// that toast every 7 s, for screenshots. Debug builds only.
    static let debugScreen = ProcessInfo.processInfo.environment["MEADOW_SCREEN"]

    func showDebugToastsIfAsked() {
        guard let kind = ProcessInfo.processInfo.environment["MEADOW_TOAST"], !kind.isEmpty else { return }
        if kind == "undo" { pressUndoOnNextPlant(); return }
        Task {
            while true {
                try? await Task.sleep(for: .seconds(3))
                switch kind {
                case "autoplant":
                    // The toast only: announceAutoPlant would schedule a real
                    // day-overview notification with an inflated count.
                    toasts.show(AutoPlantReceipt.toastText(title: "Instant Crush (feat. Julian Casablancas)"),
                                symbol: "leaf.fill", action: .init(title: "Undo") {})
                case "cover":
                    toasts.show("Cover saved to Photos.\nIn Music: \(MyMeadowPlaylist.name) › Edit › choose it.",
                                action: .init(title: "Open Music") {})
                case "first":
                    toasts.show("Made \(MyMeadowPlaylist.name) in Apple Music", action: .init(title: "Add cover") {})
                default:
                    toasts.show("Meadow can't save to Photos", symbol: nil, action: .init(title: "Open Settings") {})
                }
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }

    /// `MEADOW_TOAST=undo` presses Undo two seconds after the next
    /// "Planted …" toast appears, as a tap would. Pair with MEADOW_AUTOPLANT.
    private func pressUndoOnNextPlant() {
        Task {
            while true {
                try? await Task.sleep(for: .milliseconds(500))
                guard let toast = toasts.toasts.first(where: { $0.text.hasPrefix("Planted") }) else { continue }
                try? await Task.sleep(for: .seconds(2))
                toast.action?.perform()
                return
            }
        }
    }

    /// `MEADOW_AUTOPLANT=<store id>` pretends the Music app started that song
    /// at launch and turns auto-plant on for this run only, without touching
    /// the saved settings. The simulator has no Music app playback.
    func simulateAutoPlantIfAsked() {
        guard let storeID = ProcessInfo.processInfo.environment["MEADOW_AUTOPLANT"], !storeID.isEmpty else { return }
        let startedAt = Date.now
        autoPlanter.simulatedListening = {
            AutoPlantRule.Listening(storeID: storeID, title: "Simulated song", artist: "Auto-plant test",
                                    isPlaying: true, elapsed: Date.now.timeIntervalSince(startedAt), duration: 214)
        }
        autoPlanter.startTicking { [weak self] in
            Task { await self?.evaluateAutoPlant(.musicOrTimer) }
        }
    }
    #endif
}

/// What a failed Undo tells the person.
enum AutoPlantUndo {
    static func failureMessage(for error: Error) -> String {
        switch error {
        // The server's own sentences: not yours, too late, already collected.
        case BackendError.constraint(let code, let message) where ["MW008", "MW009", "MW010"].contains(code):
            return message
        // PGRST202: a server without 027. Only until it is deployed, which
        // must come before this build reaches testers.
        case BackendError.constraint(let code, _) where code == "PGRST202":
            return "Undo isn't available yet. The seed stays planted."
        case BackendError.notFound:
            return "That seed can't be undone."
        default:
            return "Couldn't undo that. The seed is still planted."
        }
    }
}
