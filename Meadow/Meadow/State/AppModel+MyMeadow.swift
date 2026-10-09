import Foundation
import UIKit

// MARK: - My Meadow

/// The app's side of the "My Meadow" playlist: which finds are pending, and
/// turning `MyMeadowPlaylist` outcomes into toasts. The rules themselves live
/// in `MyMeadowPlaylist`, where they can be tested without a view.
extension AppModel {
    /// Whether any My Meadow control is shown. False on the preview catalog,
    /// without an Apple Music subscription, or once permission was refused.
    var offersMyMeadow: Bool {
        myMeadow.isOffered(provider: settings.provider)
    }

    /// Collected seeds not yet in My Meadow, oldest first so the playlist
    /// reads in the order they were found. Songs added one at a time (from
    /// the player, or on collect) are not pending.
    var pendingBufferFinds: [Seed] {
        myMeadow.pending(in: collectedSeeds, since: settings.lastBufferExportAt)
    }

    var pendingBufferFindsCount: Int { pendingBufferFinds.count }

    /// "Add to My Meadow" from the player or a Garden row.
    func addToMyMeadow(_ track: MusicTrack) async {
        guard offersMyMeadow else { return }
        let hadPlaylist = myMeadow.playlistID != nil
        let outcome = await myMeadow.add(track)
        if !offerCoverIfFirst(hadPlaylist: hadPlaylist) { report(outcome) }
    }

    /// Called after a collect lands. Quiet on success, since the collect has
    /// its own toast; a failure still says so, because the person expects
    /// the song to be there.
    func autoAddToMyMeadow(_ track: MusicTrack) {
        guard offersMyMeadow, settings.autoAddToMyMeadow else { return }
        Task {
            let hadPlaylist = myMeadow.playlistID != nil
            let outcome = await myMeadow.autoAdd(track)
            if case .failed = outcome { report(outcome) } else { offerCoverIfFirst(hadPlaylist: hadPlaylist) }
        }
    }

    /// Appends every seed collected since the last append, creating the
    /// playlist on first use. The marker only moves on success, so a failed
    /// append leaves the same finds pending for the next try.
    func addNewFindsToBuffer() async {
        let finds = pendingBufferFinds
        guard offersMyMeadow, !finds.isEmpty else { return }
        // Captured before the await, so a seed collected mid-append is still
        // pending afterwards rather than skipped by the moved marker.
        let marker = finds.compactMap(\.collectedAt).max() ?? .now
        let hadPlaylist = myMeadow.playlistID != nil
        let outcome = await myMeadow.append(finds.map(\.track))
        switch outcome {
        case .added, .alreadyThere, .notMatched: settings.lastBufferExportAt = marker
        case .failed, .unavailable, .busy: break
        }
        if !offerCoverIfFirst(hadPlaylist: hadPlaylist) { report(outcome) }
    }

    // MARK: Cover

    private static let coverOfferedKey = "meadow.myMeadow.coverOffered"

    /// The first time an add creates the playlist, says so and offers the
    /// cover, once per install. True when it did, in place of the usual toast.
    @discardableResult
    private func offerCoverIfFirst(hadPlaylist: Bool) -> Bool {
        let defaults = UserDefaults.standard
        guard !hadPlaylist, myMeadow.playlistID != nil,
              !defaults.bool(forKey: Self.coverOfferedKey) else { return false }
        defaults.set(true, forKey: Self.coverOfferedKey)
        toasts.show("Made \(MyMeadowPlaylist.name) in Apple Music", symbol: "leaf.fill",
                    action: .init(title: "Add cover") { [weak self] in
                        Task { await self?.saveMyMeadowCover() }
                    })
        return true
    }

    /// Settings' "Save to Photos" and the first-add toast's "Add cover".
    /// iOS lets no app set playlist art, so the picture goes to Photos and
    /// the toast says how to set it in Music.
    func saveMyMeadowCover() async {
        switch await MyMeadowCoverSaver.save() {
        case .saved:
            toasts.show("Cover saved to Photos.\nIn Music: \(MyMeadowPlaylist.name) › Edit › choose it.",
                        symbol: "leaf.fill", action: .init(title: "Open Music") { Self.open("music://") })
        case .denied:
            toasts.show("Meadow can't save to Photos", symbol: nil,
                        action: .init(title: "Open Settings") { Self.open(UIApplication.openSettingsURLString) })
        case .failed:
            toasts.error("The cover didn't save. Try again.")
        }
    }

    private static func open(_ address: String) {
        guard let url = URL(string: address) else { return }
        UIApplication.shared.open(url)
    }

    private func report(_ outcome: MyMeadowPlaylist.Outcome) {
        guard let message = outcome.message else { return }
        if message.isError {
            toasts.error(message.text)
        } else {
            toasts.show(message.text, symbol: "music.note.list")
        }
    }
}

// MARK: - Apple Music queue

extension AppModel {
    /// Whether "Add to Apple Music queue" is shown for `track`. False on the
    /// preview catalog, without a subscription, once permission was refused,
    /// or for a song with no Apple Music catalog entry.
    func offersAppleMusicQueue(for track: MusicTrack) -> Bool {
        appleMusicQueue.isOffered(track, provider: settings.provider)
    }

    /// Puts `track` after whatever the Music app is playing, or plays it if
    /// the Music app has nothing loaded.
    func addToAppleMusicQueue(_ track: MusicTrack) async {
        guard offersAppleMusicQueue(for: track) else { return }
        let outcome = await appleMusicQueue.enqueue(track)
        // The Music app starting means Meadow's own preview should not talk
        // over it.
        if outcome == .done(.playing) { player.stop() }
        guard let message = outcome.message(for: track) else { return }
        if message.isError {
            toasts.error(message.text)
        } else {
            toasts.show(message.text, symbol: "text.line.last.and.arrowtriangle.forward")
        }
    }
}
