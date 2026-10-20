import Foundation

/// What a notification row shows about its subject, so every row says *which*
/// post, song or comment it is about.
///
/// The notification payload carries an id and at most a 140-character body,
/// which is empty for a photo or a shared song: those rows used to read
/// "Ana liked your post" with nothing under it. This combines the payload with
/// the post itself (fetched in one batch, see `NotificationSubjects`) and, for
/// a comment, what was said. Pure, so the rules are tested without a screen.
struct NotificationPreview: Hashable {

    /// The small square at the end of the row.
    enum Thumbnail: Hashable {
        /// A song's cover.
        case artwork(URL?)
        /// A post's first picture, or a video's poster frame.
        case media(PostMedia)
    }

    /// What the subject is called mid-sentence: "your post", "your photo",
    /// "“Nightcall”". Nil keeps the model's own wording.
    var subjectNoun: String?
    /// The second line: the comment, the post's words, or the song.
    var quote: String?
    /// Whether `quote` is somebody's words (drawn in quotation marks) rather
    /// than a description such as a song credit.
    var quoteIsSpeech = false
    var thumbnail: Thumbnail?

    static func make(for notification: MeadowNotification,
                     post: Activity?,
                     comment: SeedComment?) -> NotificationPreview {
        switch notification.subject {
        case .you:
            return NotificationPreview()

        case .seed(_, let title):
            // A seed's activity id is the seed's own, so the same batch that
            // resolves posts resolves the song's artist and cover.
            guard let track = post?.seed?.track else {
                return NotificationPreview(subjectNoun: "“\(title)”")
            }
            return NotificationPreview(subjectNoun: "your seed",
                                       quote: credit(track),
                                       thumbnail: .artwork(track.artworkURL))

        case .post(_, let excerpt):
            var preview = NotificationPreview()
            if let post {
                preview = describe(post)
            } else if !excerpt.isEmpty {
                // Before the post resolves, or if it cannot: the server's
                // excerpt is still better than nothing.
                preview.quote = excerpt
                preview.quoteIsSpeech = true
            }
            if notification.kind == .commented, let comment {
                // The comment is the news; the post is already named by the
                // thumbnail and the noun.
                preview.quote = comment.text
                preview.quoteIsSpeech = true
            }
            return preview
        }
    }

    private static func describe(_ post: Activity) -> NotificationPreview {
        switch post.payload {
        case .planted(let seed), .collected(let seed):
            return NotificationPreview(subjectNoun: "your seed",
                                       quote: credit(seed.track),
                                       thumbnail: .artwork(seed.track.artworkURL))

        case .text(let body, let media, let seed):
            let words = body.trimmingCharacters(in: .whitespacesAndNewlines)
            var preview = NotificationPreview()
            if let first = media.first {
                preview.thumbnail = .media(first)
                preview.subjectNoun = words.isEmpty ? noun(for: first.kind) : nil
            } else if let seed {
                preview.thumbnail = .artwork(seed.track.artworkURL)
            }
            if !words.isEmpty {
                preview.quote = words
                preview.quoteIsSpeech = true
            } else if let seed {
                preview.quote = credit(seed.track)
                if media.isEmpty { preview.subjectNoun = "the song you shared" }
            }
            return preview

        case .reply(let text, _):
            return NotificationPreview(subjectNoun: "your reply", quote: text, quoteIsSpeech: true)

        case .questCompleted(let title, _):
            return NotificationPreview(quote: title)

        // Never the subject of a notification (only the Feed groups), but
        // named sensibly if it ever were.
        case .plantedDay(let day):
            return NotificationPreview(subjectNoun: "your seeds",
                                       thumbnail: day.seeds.first.map { .artwork($0.track.artworkURL) })
        }
    }

    private static func noun(for kind: PostMedia.Kind) -> String {
        switch kind {
        case .photo: "your photo"
        case .video: "your video"
        case .gif:   "your GIF"
        }
    }

    /// "Nightcall · Kavinsky".
    static func credit(_ track: MusicTrack) -> String {
        "\(track.title) · \(track.artistName)"
    }
}
