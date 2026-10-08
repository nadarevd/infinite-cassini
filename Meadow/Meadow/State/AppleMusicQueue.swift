import Foundation
import Observation

/// What the Music app's player must offer for "Add to Apple Music queue". The
/// live one is `SystemMusicQueue` (MusicKit); the demo world and tests use
/// their own, so the rules below never need a phone with Apple Music.
protocol MusicQueueing: Sendable {
    /// Whether this account can play Apple Music at all. Never asks for
    /// permission: it decides whether the action is shown.
    func queueAccess() async -> MusicLibraryAccess

    /// Adds the catalog song `catalogID` to the end of the Music app's queue,
    /// or plays it when the Music app has nothing loaded.
    func enqueue(catalogID: String) async throws -> MusicQueuePlacement
}

/// Where a queued song ended up.
enum MusicQueuePlacement: Equatable, Sendable {
    /// After whatever the Music app already had.
    case queued
    /// The Music app had nothing loaded, so the song started playing.
    case playing
}

/// The song has no entry in the Apple Music catalog.
struct MusicQueueNotInCatalog: Error {}

/// "Add to Apple Music queue": the song goes after whatever the Music app is
/// playing. Plain state and rules, no MusicKit, so they can be tested.
@MainActor
@Observable
final class AppleMusicQueue {

    enum Outcome: Equatable {
        case done(MusicQueuePlacement)
        case notMatched
        case unavailable
        case busy
        case failed(String)
    }

    private(set) var access: MusicLibraryAccess = .unavailable
    private(set) var inFlight: Set<String> = []

    private let player: any MusicQueueing

    init(player: any MusicQueueing) {
        self.player = player
    }

    /// The Apple Music catalog id behind a track, if it has one. Preview
    /// catalog (iTunes) ids are the same store ids; a library-only song from
    /// the Music app ("library-…") has no catalog entry and so none.
    nonisolated static func catalogID(of track: MusicTrack) -> String? {
        let id = track.providerTrackID
        guard !id.isEmpty, id.allSatisfy(\.isASCIIDigit) else { return nil }
        switch track.provider {
        case .appleMusic, .previewCatalog: return id
        default: return nil
        }
    }

    /// Whether the action is shown for `track`: Apple Music is the chosen
    /// provider, the account can play it, and the track has a catalog id.
    func isOffered(_ track: MusicTrack, provider: MusicProviderKind) -> Bool {
        provider == .appleMusic && access != .unavailable && Self.catalogID(of: track) != nil
    }

    func isQueueing(_ track: MusicTrack) -> Bool {
        inFlight.contains(track.providerTrackID)
    }

    func refreshAccess() async {
        access = await player.queueAccess()
    }

    func enqueue(_ track: MusicTrack) async -> Outcome {
        guard access != .unavailable else { return .unavailable }
        guard let catalogID = Self.catalogID(of: track) else { return .notMatched }
        // A second tap while the first is in flight would queue it twice.
        guard !inFlight.contains(track.providerTrackID) else { return .busy }
        inFlight.insert(track.providerTrackID)
        defer { inFlight.remove(track.providerTrackID) }
        do {
            let placement = try await player.enqueue(catalogID: catalogID)
            access = .available
            return .done(placement)
        } catch is MusicQueueNotInCatalog {
            return .notMatched
        } catch MusicCatalogError.notAuthorized(let message) {
            // Refused in the system prompt: stop offering until access changes.
            access = .unavailable
            return .failed(message)
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

extension AppleMusicQueue.Outcome {
    /// The toast. Nil when nothing needs saying.
    func message(for track: MusicTrack) -> (text: String, isError: Bool)? {
        switch self {
        case .done(.queued):      return ("“\(track.title)” is in your Apple Music queue", false)
        case .done(.playing):     return ("Playing “\(track.title)” in Apple Music", false)
        case .notMatched:         return ("Apple Music doesn't have that song.", true)
        case .failed(let text):   return (text, true)
        case .unavailable, .busy: return nil
        }
    }
}

private extension Character {
    var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}
