import Foundation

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
        report(await myMeadow.add(track))
    }

    /// Called after a collect lands. Quiet on success, since the collect has
    /// its own toast; a failure still says so, because the person expects
    /// the song to be there.
    func autoAddToMyMeadow(_ track: MusicTrack) {
        guard offersMyMeadow, settings.autoAddToMyMeadow else { return }
        Task {
            let outcome = await myMeadow.autoAdd(track)
            if case .failed = outcome { report(outcome) }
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
        let outcome = await myMeadow.append(finds.map(\.track))
        switch outcome {
        case .added, .alreadyThere, .notMatched: settings.lastBufferExportAt = marker
        case .failed, .unavailable, .busy: break
        }
        report(outcome)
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
