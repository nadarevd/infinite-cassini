#if DEBUG
import Foundation

/// Drives the song search for recorded demo scenes: types the scene's query a
/// letter at a time, waits for results, and picks the song the scene expects.
///
/// Kept out of the sheet so the shipping view carries no demo logic at all.
@MainActor
enum SongSearchAutopilot {
    /// The track to open the confirm step with, or nil outside a planting scene.
    static func run(_ search: SongSearchModel, usesMeadowServer: Bool) async -> MusicTrack? {
        guard Autopilot.scene == .plant || Autopilot.scene == .reel, !usesMeadowServer else { return nil }

        try? await Task.sleep(for: .seconds(0.8))
        for character in Autopilot.plantQuery {
            search.query.append(character)
            try? await Task.sleep(for: .milliseconds(65))
        }

        var results: SongSearchResults?
        for _ in 0..<60 {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return nil }
            if case .results(let found) = search.phase { results = found; break }
        }
        guard let results else { return nil }

        try? await Task.sleep(for: .seconds(0.5))
        let all = [results.top] + results.others
        return all.first { $0.artistName.localizedCaseInsensitiveContains("Dua Lipa") } ?? results.top
    }
}
#endif
