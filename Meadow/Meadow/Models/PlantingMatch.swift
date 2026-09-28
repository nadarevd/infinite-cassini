import Foundation
import CoreLocation

extension Seed {
    /// Which of your own plantings a song playing elsewhere belongs to.
    ///
    /// Matched on the catalogue id alone. Apple Music store ids are the same
    /// numbers as the iTunes track ids the preview catalogue plants with, so a
    /// song heard in the Music app and the seed planted from search are one id,
    /// whatever the titles say. Titles would not do: a remaster or a live cut
    /// shares a name and is a different song.
    ///
    /// Expired seeds are left out because the full panel would describe a seed
    /// nobody can find any more. Of the rest, the nearest wins, since that is
    /// the one you could walk to; with no fix yet, the newest, which is what
    /// `plantedSeeds` lists first.
    ///
    /// Pure, with `now` and the coordinate passed in, so the rule can be
    /// checked without the app (see `Tests/PlantingMatchChecks.swift`).
    static func nearestPlanting(of trackID: String, in seeds: [Seed],
                                from coordinate: CLLocationCoordinate2D?,
                                now: Date = .now) -> Seed? {
        let matches = seeds.filter { $0.track.providerTrackID == trackID && !$0.isExpired(at: now) }
        guard let coordinate else { return matches.first }
        return matches.min { $0.distance(from: coordinate) < $1.distance(from: coordinate) }
    }
}
