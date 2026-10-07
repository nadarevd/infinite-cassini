import XCTest
@testable import Meadow

fileprivate let ana = ActivityActor(id: UUID(), displayName: "Ana", handle: "ana")
fileprivate let ben = ActivityActor(id: UUID(), displayName: "Ben", handle: "ben")
fileprivate let me = ActivityActor(id: UUID(), displayName: "Me", handle: "me")
fileprivate let now = Date(timeIntervalSince1970: 1_757_000_000)
fileprivate let art = URL(string: "https://example.com/cover.jpg")!
fileprivate let photoURL = URL(string: "https://example.com/photo.jpg")!

/// Every notification row must say which thing it is about, and every tap
/// must go somewhere sensible. Both rules are pure, so they are pinned here.
final class NotificationPreviewTests: XCTestCase {

    // MARK: - What the row shows

    func testWrittenPostIsQuoted() {
        let post = activity(.text(body: "  Under the bridge  ", media: [], seed: nil))
        let preview = NotificationPreview.make(for: note(.liked, post.id), post: post, comment: nil)
        check(preview.quote == "Under the bridge", "a written post is quoted, trimmed")
        check(preview.quoteIsSpeech, "a post's words are speech")
        check(preview.thumbnail == nil, "no picture to show")
        check(note(.liked, post.id).message(calling: preview.subjectNoun) == "Ana liked your post",
              "the sentence keeps saying 'your post'")
    }

    func testPhotoOnlyPostIsNamedAndShown() {
        let media = PostMedia(kind: .photo, url: photoURL)
        let post = activity(.text(body: "", media: [media], seed: nil))
        let preview = NotificationPreview.make(for: note(.liked, post.id), post: post, comment: nil)
        check(preview.thumbnail == .media(media), "the photo is the row's picture")
        check(preview.subjectNoun == "your photo", "and the sentence calls it a photo")
        check(preview.quote == nil, "with no words to quote")
    }

    func testSongPostShowsCoverAndCredit() {
        let post = activity(.text(body: "", media: [], seed: seed()))
        let preview = NotificationPreview.make(for: note(.liked, post.id), post: post, comment: nil)
        check(preview.thumbnail == .artwork(art), "the cover is the row's picture")
        check(preview.quote == "Nightcall · Kavinsky", "the song is credited")
        check(!preview.quoteIsSpeech, "a credit is not somebody's words")
        check(preview.subjectNoun == "the song you shared", "the sentence names the song post")
    }

    func testPlantingResolvesToItsSeed() {
        let planted = seed()
        let post = activity(.planted(planted), id: planted.id)
        let preview = NotificationPreview.make(for: note(.liked, post.id), post: post, comment: nil)
        check(preview.subjectNoun == "your seed", "a planting is a seed")
        check(preview.thumbnail == .artwork(art), "shown by its cover")
    }

    func testCommentQuotesTheComment() {
        let post = activity(.text(body: "My post", media: [], seed: nil))
        let n = note(.commented, post.id)
        let said = comment(on: post.id, by: ana, "Worth every step", at: now)
        let preview = NotificationPreview.make(for: n, post: post, comment: said)
        check(preview.quote == "Worth every step", "the comment is the news")
    }

    func testUnresolvedPostFallsBackToExcerpt() {
        let n = MeadowNotification(kind: .liked, subject: .post(id: UUID(), excerpt: "From the server"),
                                   actors: [ana], actorCount: 1, lastEventAt: now)
        let preview = NotificationPreview.make(for: n, post: nil, comment: nil)
        check(preview.quote == "From the server", "before the batch lands, the payload's excerpt shows")
    }

    func testSeedMilestoneUsesTitleUntilResolved() {
        let n = MeadowNotification(kind: .trending, subject: .seed(id: UUID(), title: "Teardrop"),
                                   actors: [], actorCount: 0, lastEventAt: now)
        let bare = NotificationPreview.make(for: n, post: nil, comment: nil)
        check(n.message(calling: bare.subjectNoun) == "“Teardrop” is gaining traction",
              "unchanged copy without the seed")
        let resolved = NotificationPreview.make(for: n, post: activity(.planted(seed())), comment: nil)
        check(n.message(calling: resolved.subjectNoun) == "Your seed is gaining traction",
              "a sentence that opens on the subject is capitalised")
        check(resolved.quote == "Nightcall · Kavinsky", "and the song is credited underneath")
    }

    // MARK: - Which comment to quote

    func testCommentPicksNewestByLeadActor() {
        let postID = UUID()
        let n = MeadowNotification(kind: .commented, subject: .post(id: postID, excerpt: ""),
                                   actors: [ben, ana], actorCount: 2, lastEventAt: now)
        let pool = [
            comment(on: postID, by: ana, "Ana newer", at: now),
            comment(on: postID, by: ben, "Ben older", at: now.addingTimeInterval(-600)),
            comment(on: postID, by: ben, "Ben newest", at: now.addingTimeInterval(-60)),
            comment(on: postID, by: me, "Mine", at: now.addingTimeInterval(10)),
            comment(on: UUID(), by: ben, "Elsewhere", at: now.addingTimeInterval(20)),
        ]
        check(NotificationSubjects.comment(for: n, in: pool)?.text == "Ben newest",
              "the newest comment by the person the row leads with, on this post")

        let onlyStrangers = [comment(on: postID, by: me, "Mine", at: now)]
        check(NotificationSubjects.comment(for: n, in: onlyStrangers) == nil,
              "never quotes someone the row does not name")
    }

    // MARK: - Where a tap goes

    func testRouting() {
        let text = activity(.text(body: "Hi", media: [], seed: nil))
        check(NotificationDestination.of(note(.liked, text.id), post: text) == .post(text),
              "a liked post opens the post")
        check(NotificationDestination.of(note(.liked, text.id), post: nil) == .resolvePost(text.id),
              "an unresolved post is fetched on tap")

        let planted = seed()
        let planting = activity(.planted(planted), id: planted.id)
        check(NotificationDestination.of(note(.liked, planting.id), post: planting) == .seed(planted.id),
              "a liked planting opens the seed")
        check(NotificationDestination.of(note(.commented, planting.id), post: planting) == .post(planting),
              "a comment opens the thread it is in")

        let seedNote = MeadowNotification(kind: .pickedUp, subject: .seed(id: planted.id, title: "x"),
                                          actors: [ana], actorCount: 1, lastEventAt: now)
        check(NotificationDestination.of(seedNote, post: nil) == .seed(planted.id), "a pickup opens the seed")

        let follow = MeadowNotification(kind: .followed, subject: .you,
                                        actors: [ana], actorCount: 1, lastEventAt: now)
        check(NotificationDestination.of(follow, post: nil) == .profile(ana.id), "a follow opens the follower")
    }

    // MARK: - Fixtures

    private func note(_ kind: MeadowNotification.Kind, _ postID: UUID) -> MeadowNotification {
        MeadowNotification(kind: kind, subject: .post(id: postID, excerpt: ""),
                           actors: [ana], actorCount: 1, lastEventAt: now)
    }

    private func activity(_ payload: Activity.Payload, id: UUID = UUID()) -> Activity {
        Activity(id: id, actor: me, createdAt: now, payload: payload, counts: .init())
    }

    private func seed() -> Seed {
        var seed = Seed(id: UUID(), planterID: me.id,
                        track: MusicTrack(provider: .previewCatalog, providerTrackID: "1",
                                          title: "Nightcall", artistName: "Kavinsky",
                                          artworkURL: art, previewURL: nil),
                        message: nil, latitude: 0, longitude: 0, createdAt: now,
                        expiresAt: now.addingTimeInterval(86_400))
        seed.placeIDs = []
        return seed
    }

    private func comment(on postID: UUID, by actor: ActivityActor, _ text: String, at date: Date) -> SeedComment {
        SeedComment(id: UUID(), seedID: postID, authorID: actor.id, authorHandle: actor.handle,
                    authorDisplayName: actor.displayName, authorAvatarURL: nil, text: text, createdAt: date)
    }
}
