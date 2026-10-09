import XCTest
@testable import Meadow

/// The demo onboarding (`MEADOW_AUTOPILOT=onboarding`) saves its profile to
/// `MockBackend`, so the mock has to treat a favourite song the way the
/// server does, or a song production refuses would pass in the demo.
@MainActor
final class MockFavoriteSongTests: XCTestCase {

    private let store = MusicTrack(provider: .previewCatalog, providerTrackID: "1440857781",
                                   title: "Song", artistName: "Artist",
                                   artworkURL: URL(string: "https://is1-ssl.mzstatic.com/image/a.jpg"),
                                   previewURL: URL(string: "https://audio-ssl.itunes.apple.com/a.m4a"),
                                   externalURL: URL(string: "https://music.apple.com/song/1440857781"))

    func testTheGuardRefusesWhatTheServerRefuses() {
        check((try? MockBackend.guardFavoriteTrack(nil)) != nil, "no song is fine")
        check((try? MockBackend.guardFavoriteTrack(store)) != nil, "a catalogue song on Apple's hosts passes")

        var offHost = store
        offHost.previewURL = URL(string: "https://example.com/a.m4a")
        var library = store
        library.providerTrackID = "i.ABC123"
        for (song, rule) in [(offHost, "a link off Apple's hosts"), (library, "a library id")] {
            XCTAssertThrowsError(try MockBackend.guardFavoriteTrack(song), rule) { error in
                XCTAssertEqual(FriendlyError.message(for: error, context: .signUp),
                               FriendlyError.songRejected, "\(rule) reads as the song refusal")
            }
        }
    }

    func testTheMockStoresTheSongAsProductionWould() async throws {
        let backend = MockBackend()
        let original = try await backend.currentProfile()

        var profile = original
        var musicKitArt = store
        musicKitArt.artworkURL = URL(string: "musicKit://artwork/transient/300x300?id=x")
        profile.favoriteTrack = musicKitArt
        try await backend.updateProfile(profile)
        let saved = try await backend.currentProfile().favoriteTrack
        check(saved?.providerTrackID == store.providerTrackID, "the song is kept")
        check(saved?.artworkURL == nil, "musicKit:// artwork is dropped, not refused")

        profile.favoriteTrack = MusicTrack(provider: .appleMusic, providerTrackID: "i.ABC123",
                                      title: "Song", artistName: "Artist")
        try await backend.updateProfile(profile)
        let dropped = try await backend.currentProfile().favoriteTrack
        check(dropped == nil, "a library-only song is not saved")

        // The test host's demo world is somebody's simulator; leave it as found.
        try await backend.updateProfile(original)
    }
}
