import Foundation

/// A walk measured in songs: "my way home is not 6 km, it's 12 songs".
///
/// Plain rules, no MapKit and no MusicKit, so they can be tested. The sheet
/// asks Apple Maps how long the walk takes, then this fills that time with
/// songs from your garden.
enum WalkPlaylist {
    /// What a song without a known length is counted as.
    static let assumedSongLength: TimeInterval = 210
    /// Walks shorter than a song, or longer than a day out, are not offered.
    static let walkRange: ClosedRange<TimeInterval> = 60...(6 * 3600)

    struct Pick: Equatable {
        var tracks: [MusicTrack]
        /// Sum of the picked songs' lengths.
        var total: TimeInterval
        /// The walk the songs were picked for.
        var target: TimeInterval
        /// True when the garden ran out before the walk did.
        var isShort: Bool { total < target - assumedSongLength / 2 }
    }

    static func length(of track: MusicTrack) -> TimeInterval {
        guard let ms = track.durationMillis, ms > 0 else { return assumedSongLength }
        return TimeInterval(ms) / 1000
    }

    /// Songs from `pool` whose lengths add up to about `walk` seconds.
    ///
    /// Duplicate songs count once. Songs are taken in a shuffled order (pass
    /// a seeded generator to get the same pick twice): every song that still
    /// fits before you arrive goes in, then one last song is added if it ends
    /// the music closer to your arrival than stopping there would.
    static func pick<G: RandomNumberGenerator>(for walk: TimeInterval, from pool: [MusicTrack],
                                               using generator: inout G) -> Pick {
        var seen = Set<String>()
        let unique = pool.filter { seen.insert($0.id).inserted }.shuffled(using: &generator)
        var picked: [MusicTrack] = []
        var left: [MusicTrack] = []
        var total: TimeInterval = 0
        for track in unique {
            if total + length(of: track) <= walk {
                picked.append(track)
                total += length(of: track)
            } else {
                left.append(track)
            }
        }
        // The closest finish among the songs that did not fit. An empty
        // playlist always takes one, however long.
        if let last = left.min(by: { length(of: $0) < length(of: $1) }) {
            let over = total + length(of: last) - walk
            if picked.isEmpty || over < walk - total {
                picked.append(last)
                total += length(of: last)
            }
        }
        return Pick(tracks: picked, total: total, target: walk)
    }

    static func pick(for walk: TimeInterval, from pool: [MusicTrack]) -> Pick {
        var generator = SystemRandomNumberGenerator()
        return pick(for: walk, from: pool, using: &generator)
    }

    /// "Walk to Union Station · 12 songs"
    static func playlistName(destination: String, songs: Int) -> String {
        let place = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        let walk = place.isEmpty ? "My walk" : "Walk to \(place)"
        return "\(walk) · \(songs) \(songs == 1 ? "song" : "songs")"
    }

    /// "34 min" or "1 h 12 min"
    static func minutesText(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        guard minutes >= 60 else { return "\(minutes) min" }
        let rest = minutes % 60
        return rest == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(rest) min"
    }
}
