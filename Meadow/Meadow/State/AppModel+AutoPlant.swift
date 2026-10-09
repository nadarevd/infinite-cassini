import Foundation
import UIKit
#if DEBUG
import os
#endif

/// Auto-plant: the Music app's song is planted where you hear it. The rules
/// are `AutoPlantRule`; this is only where they meet the app.
extension AppModel {

    /// Whether this account may use auto-plant. The server's word on the
    /// account, not `isPremium`, which is hard false for the whole free beta.
    /// Every account made before 2026-11-04 is premium on the server (026).
    var canAutoPlant: Bool {
        #if DEBUG
        if settings.devPremiumOverride { return true }
        #endif
        return me?.isPremium == true
    }

    /// The settings switch. Turning it on turns the Music app integration on
    /// too, asking for permission, because auto-plant has nothing to read
    /// without it. Stays off if that is refused.
    func setAutoPlant(_ enabled: Bool) async {
        guard enabled else { settings.autoPlant = false; return }
        guard canAutoPlant else { return }
        if !settings.showsAppleMusic { await setShowsAppleMusic(true) }
        settings.autoPlant = settings.showsAppleMusic
    }

    /// The foreground timer runs while the setting is on and the Music app is
    /// being watched. Premium and foreground are checked on each tick, since
    /// the profile loads after this first runs.
    func syncAutoPlantTimer() {
        guard settings.autoPlant else { autoPlanter.stopTicking(); return }
        autoPlanter.startTicking { [weak self] in
            Task { await self?.evaluateAutoPlant(.musicOrTimer) }
        }
    }

    func evaluateAutoPlant(_ trigger: AutoPlantRule.Trigger) async {
        let foreground = UIApplication.shared.applicationState == .active
        var listening = systemMusic.listening()
        var conditions = AutoPlantRule.Conditions(enabled: settings.autoPlant && settings.showsAppleMusic,
                                                  showsAppleMusic: systemMusic.isRunning,
                                                  isPremium: canAutoPlant, isForeground: foreground,
                                                  isCollecting: collectSession.isRunning)
        #if DEBUG
        if let simulated = autoPlanter.simulatedListening {
            listening = simulated()
            conditions.enabled = true
            conditions.showsAppleMusic = true
        }
        #endif
        guard conditions.allow(trigger) else { return }
        let surroundings = AutoPlantRule.Surroundings(location: location.actionableCoordinate,
                                                      plantings: plantedSeeds, home: settings.autoPlantHome)
        let decision = await autoPlanter.evaluate(listening, in: surroundings,
                                                  inBackground: !foreground) { [weak self] song in
            await self?.autoPlant(song, inBackground: !foreground)
        }
        #if DEBUG
        if let decision {
            Logger(subsystem: "com.dnadarevic.Meadow", category: "autoplant")
                .notice("auto-plant: \(String(describing: decision), privacy: .public)")
        }
        #endif
    }

    /// Through `plantSeed`, the manual plant's own path, so the same location
    /// and allowance checks apply. Nil when that refused or failed.
    private func autoPlant(_ song: AutoPlantRule.Listening, inBackground: Bool) async -> Seed? {
        guard let storeID = song.storeID else { return nil }
        let track = await systemMusic.plantableTrack(storeID: storeID, for: song)
        guard await plantSeed(track: track, message: nil) == .planted else { return nil }
        if inBackground, settings.notificationsEnabled {
            // shortcut: no Undo action, because there is no unplant path on
            // the server yet. Tapping it opens the app.
            NotificationService.notify(title: "Planted “\(song.title)” here", body: song.artist)
        }
        return plantedSeeds.first { $0.track.providerTrackID == storeID }
    }

    #if DEBUG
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
