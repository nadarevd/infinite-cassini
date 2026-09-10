import Foundation

/// Standalone checks for the notification collapse rule: no app, server, or
/// simulator.
///
/// The rule the inbox rests on is "one row per subject, not per event", and
/// the two things that can break it are both testable without a UI: the
/// identity that decides what folds into what, and the sentence that identity
/// ends up producing.
@main
struct NotificationCollapseChecks {

    static let ana = ActivityActor(id: UUID(), displayName: "Ana", handle: "ana")
    static let ben = ActivityActor(id: UUID(), displayName: "Ben", handle: "ben")
    static let kip = ActivityActor(id: UUID(), displayName: "Kip", handle: "kip")
    static let post = UUID()
    static let seed = UUID()
    static let now = Date(timeIntervalSince1970: 1_757_000_000)

    static func main() {
        // MARK: Identity — what folds into what

        check(liked(post).id == liked(post).id,
              "the same action on the same post is the same row")

        check(liked(post).id != commented(post).id,
              "a like and a comment on one post are two rows")

        check(liked(post).id != liked(UUID()).id,
              "the same action on two posts is two rows")

        check(note(.grew(.bloom)).id != note(.grew(.tree)).id,
              "growing into a Bloom and later a Tree are two things that happened")

        check(note(.grew(.tree)).id == note(.grew(.tree)).id,
              "reaching the same stage twice is one row")

        // Identity must not move when the row does.
        var drifting = liked(post)
        let before = drifting.id
        drifting.absorb(actor: ben, at: now.addingTimeInterval(60))
        check(drifting.id == before,
              "absorbing an event does not change the row's identity")

        // MARK: Absorbing — counts, ordering, and the repeat actor

        var row = liked(post)                       // Ana, 1
        row.absorb(actor: ben, at: now + 10)
        check(row.actorCount == 2, "a second person counts two")
        check(row.actors.first == ben, "the most recent actor leads")

        row.absorb(actor: ana, at: now + 20)
        check(row.actorCount == 2,
              "the same person acting again is not a second person")
        check(row.actors.first == ana, "…but they do move to the front")

        var windowed = liked(post)
        for actor in [ben, kip, ActivityActor(id: UUID(), displayName: "Sam", handle: "sam")] {
            windowed.absorb(actor: actor, at: now + 30)
        }
        check(windowed.actorCount == 4, "the count keeps going")
        check(windowed.actors.count == 3, "the faces are windowed at three")

        var read = liked(post)
        read.isRead = true
        read.absorb(actor: ben, at: now + 40)
        check(read.isRead == false, "a new event makes a read row unread again")

        var stale = liked(post)
        stale.absorb(actor: ben, at: now - 500)
        check(stale.lastEventAt == now,
              "an event that arrives late does not drag the row backwards")

        // Milestones have nobody to absorb.
        var milestone = note(.grew(.tree))
        milestone.absorb(actor: nil, at: now + 60)
        check(milestone.actorCount == 0, "a milestone gains no actors")
        check(milestone.lastEventAt == now + 60, "…but it does move to the top")

        // MARK: The sentence

        check(liked(post).message == "Ana liked your post", "one actor is named")

        var two = liked(post)
        two.absorb(actor: ben, at: now + 10)
        check(two.message == "Ben and Ana liked your post", "two actors are both named")

        var many = liked(post)
        many.absorb(actor: ben, at: now + 10)
        many.absorb(actor: kip, at: now + 20)
        check(many.message == "Kip and 2 others liked your post",
              "three or more counts the rest")

        // The plural that a `Text(inflect:)` would have handled for us.
        // Reached when the count outruns the names in hand — a server that
        // windows actors can hand back two people and one face.
        var singular = liked(post)
        singular.actorCount = 2
        check(singular.message == "Ana and 1 other liked your post",
              "one other is singular")

        check(two.message == "Ben and Ana liked your post",
              "two known names are both spelled out rather than counted")

        check(pickedUp().message == "Ana picked up “Nightcall”",
              "a seed is named by its song, not called 'your post'")

        check(note(.grew(.tree)).message == "“Nightcall” grew into a Tree",
              "a milestone reads without an actor")

        check(note(.trending).message == "“Nightcall” is gaining traction",
              "trending reads without an actor")

        let follow = MeadowNotification(kind: .followed, subject: .you,
                                        actors: [ana], actorCount: 1, lastEventAt: now)
        check(follow.message == "Ana followed you", "a follow has no object but you")

        // MARK: The excerpt is the row's second line, never the sentence

        check(liked(post).excerpt == "Found this one under a bridge.",
              "a post's own words are available separately")
        check(pickedUp().excerpt == nil, "a seed has no excerpt")

        let blank = MeadowNotification(kind: .liked, subject: .post(id: post, excerpt: ""),
                                       actors: [ana], actorCount: 1, lastEventAt: now)
        check(blank.excerpt == nil, "an empty excerpt is no excerpt")

        print("Passed \(passed) notification collapse checks.")
    }

    // MARK: - Fixtures

    static func liked(_ id: UUID) -> MeadowNotification {
        MeadowNotification(kind: .liked,
                           subject: .post(id: id, excerpt: "Found this one under a bridge."),
                           actors: [ana], actorCount: 1, lastEventAt: now)
    }

    static func commented(_ id: UUID) -> MeadowNotification {
        MeadowNotification(kind: .commented,
                           subject: .post(id: id, excerpt: ""),
                           actors: [ana], actorCount: 1, lastEventAt: now)
    }

    static func pickedUp() -> MeadowNotification {
        MeadowNotification(kind: .pickedUp,
                           subject: .seed(id: seed, title: "Nightcall"),
                           actors: [ana], actorCount: 1, lastEventAt: now)
    }

    static func note(_ kind: MeadowNotification.Kind) -> MeadowNotification {
        MeadowNotification(kind: kind,
                           subject: .seed(id: seed, title: "Nightcall"),
                           actors: [], actorCount: 0, lastEventAt: now)
    }

    // MARK: - Harness

    private static var passed = 0

    private static func check(_ condition: @autoclosure () -> Bool, _ name: String) {
        if !condition() { fail(name) }
        passed += 1
    }

    private static func fail(_ name: String) -> Never {
        FileHandle.standardError.write(Data("Failed: \(name)\n".utf8))
        exit(1)
    }
}
