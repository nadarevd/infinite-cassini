import Foundation

/// Where a repeat song's conversation stands.
///
/// `unavailable` is its own state, not a failure: until the server has the
/// thread (024_repeat_song_comments.sql), the panel says so and offers no
/// field to write in, rather than an error on every song.
enum RepeatSongThread: Equatable {
    case loading
    case loaded([SeedComment])
    case unavailable
    case failed

    var comments: [SeedComment]? {
        if case .loaded(let comments) = self { return comments }
        return nil
    }

    /// Only a thread that loaded can be written to.
    var acceptsComments: Bool { comments != nil }
}
