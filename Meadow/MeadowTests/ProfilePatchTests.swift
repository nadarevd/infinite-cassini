import XCTest
@testable import Meadow

/// The favourite song a profile write sends must pass the server's URL guard
/// (014, MW006), or the whole profile is refused and onboarding fails.
final class ProfilePatchTests: XCTestCase {

    func testFavoriteSongKeepsOnlyWhatTheServerAccepts() {
        let song = MusicTrack(provider: .appleMusic, providerTrackID: "1440857781",
                              title: "Song", artistName: "Artist",
                              artworkURL: URL(string: "musicKit://artwork/transient/300x300?id=x"),
                              previewURL: URL(string: "https://audio-ssl.itunes.apple.com/a.m4a"),
                              externalURL: URL(string: "https://music.apple.com/song/1440857781"))
        let kept = patch(song)
        check(kept?.artworkURL == nil, "musicKit:// artwork dropped")
        check(kept?.previewURL == song.previewURL, "Apple preview kept")
        check(kept?.externalURL == song.externalURL, "store link kept")
        check(patch(MusicTrack(provider: .appleMusic, providerTrackID: "i.ABC123",
                               title: "Song", artistName: "Artist")) == nil,
              "a library-only song is not written")

        let accepts = { MusicTrack.appleMediaURL(URL(string: $0)) != nil }
        check(accepts("https://is1-ssl.mzstatic.com/image/a.jpg"), "mzstatic subdomain")
        check(accepts("https://apple.com"), "bare host")
        check(!accepts("http://music.apple.com/song/1"), "plain http refused")
        check(!accepts("https://apple.com.evil.example/a"), "lookalike host refused")
        check(!accepts("https://notapple.com/a"), "suffix without a dot refused")
    }

    private func patch(_ song: MusicTrack) -> MusicTrack? {
        ProfilePatch(UserProfile(id: UUID(), handle: "h", displayName: "d", favoriteTrack: song)).favoriteTrack
    }
}
