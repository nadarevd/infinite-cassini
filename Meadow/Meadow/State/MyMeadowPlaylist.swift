import Foundation
import Observation

/// What a music library must offer for "My Meadow" to work. The live one is
/// `AppleMusicLibrary` (MusicKit); the demo world uses `DemoMusicLibrary`, and
/// tests their own fake, so the rules below never need a phone with Apple Music.
protocol MusicLibraryWriting: Sendable {
    /// Whether this account can add songs to its library at all. Never asks
    /// for permission: it decides whether the action is shown, and showing a
    /// button must not raise a system prompt.
    func libraryAccess() async -> MusicLibraryAccess

    /// Adds the tracks to the playlist `playlistID` names, or failing that to
    /// one called `name` (found, else created). Songs already in it are skipped.
    func append(_ tracks: [MusicTrack], playlistID: String?, name: String) async throws -> PlaylistAppendResult
}

enum MusicLibraryAccess: Equatable {
    /// Subscribed and allowed. Adding works.
    case available
    /// Never asked. Show the action; the first add raises the system prompt.
    case notDetermined
    /// No subscription, no cloud library, or permission refused.
    case unavailable
}

struct PlaylistAppendResult: Equatable {
    var playlistID: String
    var playlistName: String
    var added: Int
    var skipped: Int
}

/// The one Apple Music playlist Meadow keeps for you: "My Meadow".
///
/// Plain state and rules, no MusicKit and no views, so they can be tested.
/// It remembers which songs it has put there so a collect does not add the
/// same song twice and the player can show a checkmark. That record is a
/// hint, not the truth: a manual add always asks the library, which skips
/// songs already in the playlist, so a song deleted in the Music app can be
/// added again.
@MainActor
@Observable
final class MyMeadowPlaylist {
    nonisolated static let name = "My Meadow"

    enum Outcome: Equatable {
        case added(playlist: String)
        case alreadyThere
        case notMatched
        case unavailable
        case busy
        case failed(String)
    }

    private(set) var access: MusicLibraryAccess = .unavailable
    /// Store ids (iTunes and Apple Music share them) of songs added so far.
    private(set) var addedTrackIDs: Set<String>
    private(set) var inFlight: Set<String> = []
    /// The library playlist's id once it exists, kept so a renamed playlist is
    /// still the one we append to.
    var playlistID: String? {
        didSet { defaults.set(playlistID, forKey: Keys.playlistID) }
    }

    private let library: any MusicLibraryWriting
    private let defaults: UserDefaults

    private enum Keys {
        static let trackIDs = "meadow.myMeadow.trackIDs"
        static let playlistID = "meadow.myMeadow.playlistID"
    }

    init(library: any MusicLibraryWriting, defaults: UserDefaults = .standard) {
        self.library = library
        self.defaults = defaults
        addedTrackIDs = Set(defaults.stringArray(forKey: Keys.trackIDs) ?? [])
        playlistID = defaults.string(forKey: Keys.playlistID)
    }

    /// Whether any "Add to My Meadow" control should be on screen. The preview
    /// catalog has no library to add to, so it hides everything.
    func isOffered(provider: MusicProviderKind) -> Bool {
        provider == .appleMusic && access != .unavailable
    }

    func contains(_ track: MusicTrack) -> Bool {
        addedTrackIDs.contains(track.providerTrackID)
    }

    func isAdding(_ track: MusicTrack) -> Bool {
        inFlight.contains(track.providerTrackID)
    }

    /// Collected seeds collected after `marker` whose song is not already
    /// recorded, oldest first so the playlist reads in the order found.
    func pending(in collected: [Seed], since marker: Date?) -> [Seed] {
        let marker = marker ?? .distantPast
        return collected
            .filter { ($0.collectedAt ?? .distantPast) > marker && !contains($0.track) }
            .sorted { ($0.collectedAt ?? .distantPast) < ($1.collectedAt ?? .distantPast) }
    }

    func refreshAccess() async {
        access = await library.libraryAccess()
    }

    /// One song, from a button. Always asks the library, see the type comment.
    func add(_ track: MusicTrack) async -> Outcome {
        await append([track])
    }

    /// One song, because it was just collected. Skips songs already recorded,
    /// so collecting the same song twice adds it once.
    func autoAdd(_ track: MusicTrack) async -> Outcome {
        guard !contains(track) else { return .alreadyThere }
        return await append([track])
    }

    /// Several songs at once, for the Garden's "add new finds".
    func append(_ tracks: [MusicTrack]) async -> Outcome {
        guard access != .unavailable else { return .unavailable }
        let ids = tracks.map(\.providerTrackID)
        // A second tap while the first is still talking to Apple Music would
        // race it to create the playlist and make two of them.
        guard !ids.isEmpty, inFlight.isDisjoint(with: ids) else { return .busy }
        inFlight.formUnion(ids)
        defer { inFlight.subtract(ids) }
        do {
            let result = try await library.append(tracks, playlistID: playlistID, name: Self.name)
            record(result, ids: ids)
            if result.added > 0 { return .added(playlist: result.playlistName) }
            return result.skipped == tracks.count ? .notMatched : .alreadyThere
        } catch MusicCatalogError.notAuthorized(let message) {
            // Refused in the system prompt: stop offering until access changes.
            access = .unavailable
            return .failed(message)
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Signing out forgets whose playlist this was.
    func forget() {
        addedTrackIDs = []
        defaults.removeObject(forKey: Keys.trackIDs)
        playlistID = nil
    }

    private func record(_ result: PlaylistAppendResult, ids: [String]) {
        access = .available
        // Nothing matched and no playlist exists yet: no id to remember.
        guard !result.playlistID.isEmpty else { return }
        // A different id means the old playlist was deleted and a new one
        // made, so nothing recorded before is in it any more.
        if playlistID != result.playlistID { addedTrackIDs = [] }
        playlistID = result.playlistID
        addedTrackIDs.formUnion(ids)
        defaults.set(Array(addedTrackIDs), forKey: Keys.trackIDs)
    }
}

extension MyMeadowPlaylist.Outcome {
    /// The toast for an add someone asked for. Nil when nothing needs saying.
    var message: (text: String, isError: Bool)? {
        switch self {
        case .added(let playlist): return ("Added to “\(playlist)”", false)
        case .alreadyThere:        return ("Already in “\(MyMeadowPlaylist.name)”", false)
        case .notMatched:          return ("Apple Music doesn't have that song.", true)
        case .failed(let text):    return (text, true)
        case .unavailable, .busy:  return nil
        }
    }
}
