import XCTest
@testable import Meadow

fileprivate let alex = ActivityActor(id: UUID(), displayName: "Alex", handle: "alex")
fileprivate let ben = ActivityActor(id: UUID(), displayName: "Ben", handle: "ben")
fileprivate let now = Date(timeIntervalSince1970: 1_757_000_000)

/// The inbox's burst rule: one person doing one thing to many subjects is one
/// line, and so are milestones landing together. The push sender groups the
/// same way (server 053, auth/src/push.js).
final class NotificationGroupTests: XCTestCase {

    func testOnePersonsBurstIsOneLine() {
        let picks = (0..<12).map { pick(by: alex, at: now - Double($0) * 30) }
        let groups = NotificationGroup.group(picks)
        check(groups.count == 1, "twelve pickups by Alex are one line")
        check(groups[0].count == 12, "that counts twelve")
        check(groups[0].message == "Alex picked up 12 of your seeds", "and says so")
        check(groups[0].lead == picks[0], "led by the newest")
        check(groups[0].id == "group/\(picks[0].id)", "with an id of its own")
    }

    func testWhatStaysApart() {
        let groups = NotificationGroup.group([
            pick(by: alex, at: now),
            pick(by: ben, at: now - 10),
            pick(by: alex, at: now - 20),
            liked(by: alex, at: now - 30),
            follow(by: alex, at: now - 40),
            follow(by: ben, at: now - 50),
        ])
        check(groups.map(\.count) == [2, 1, 1, 1, 1],
              "two people, two kinds and follows each stay their own line")
        check(groups[1].lead.actors == [ben], "Ben's pickup keeps its place")
        check(groups[1].id == groups[1].lead.id, "a single line keeps the row's own id")
    }

    func testManyPeopleOnOneSubjectAlreadyCounts() {
        var row = pick(by: alex, at: now)
        row.absorb(actor: ben, at: now)
        let groups = NotificationGroup.group([row, pick(by: alex, at: now - 10)])
        check(groups.count == 2, "a row that already counts people does not fold into Alex's burst")
    }

    func testTheWindow() {
        let groups = NotificationGroup.group([
            pick(by: alex, at: now),
            pick(by: alex, at: now - 50 * 60),
            pick(by: alex, at: now - 3 * 60 * 60),
        ])
        check(groups.map(\.count) == [2, 1], "a pickup hours earlier is its own line")
    }

    func testMilestones() {
        let groups = NotificationGroup.group([
            grew(.bloom, at: now), grew(.bloom, at: now - 5), grew(.tree, at: now - 6),
            trending(at: now - 7), trending(at: now - 8),
        ])
        check(groups.map(\.message) == ["2 of your seeds grew into a Bloom",
                                        "“Nightcall” grew into a Tree",
                                        "2 of your seeds are gaining traction"],
              "milestones landing together are one line per kind")
        check(groups[0].lead.actorPhrase.isEmpty, "with nobody to name")
    }

    func testPostsAndCopy() {
        let groups = NotificationGroup.group([liked(by: alex, at: now), liked(by: alex, at: now - 1),
                                              liked(by: alex, at: now - 2)])
        check(groups[0].action == "liked 3 of your posts", "posts are counted as posts")
        check(!groups[0].message.contains("\u{2014}"), "no em dashes")
    }

    func testReadState() {
        var read = pick(by: alex, at: now - 1)
        read.isRead = true
        let groups = NotificationGroup.group([pick(by: alex, at: now), read])
        check(!groups[0].isRead, "a group with anything unread reads unread")
        var both = read
        both.isRead = true
        check(NotificationGroup.group([read, both])[0].isRead, "and read once all of it is")
    }

    func testSummaryPushOpensThePerson() {
        let tapped = RemotePush.notification(from: ["kind": "pickedUp", "subject_kind": "you",
                                                    "event_count": "12", "actor_id": alex.id.uuidString,
                                                    "actor_name": "Alex"])
        check(tapped.flatMap { NotificationDestination.of($0, post: nil) } == .profile(alex.id),
              "a summary push opens the person who did it")
        let milestone = RemotePush.notification(from: ["kind": "grew.bloom", "subject_kind": "you", "event_count": "3"])
        check(milestone != nil && NotificationDestination.of(milestone!, post: nil) == nil,
              "a milestone summary just opens the app")
    }

    // MARK: - Rows

    private func pick(by actor: ActivityActor, at date: Date) -> MeadowNotification {
        MeadowNotification(kind: .pickedUp, subject: .seed(id: UUID(), title: "Nightcall"),
                           actors: [actor], actorCount: 1, lastEventAt: date)
    }

    private func liked(by actor: ActivityActor, at date: Date) -> MeadowNotification {
        MeadowNotification(kind: .liked, subject: .post(id: UUID(), excerpt: "hi"),
                           actors: [actor], actorCount: 1, lastEventAt: date)
    }

    private func follow(by actor: ActivityActor, at date: Date) -> MeadowNotification {
        MeadowNotification(kind: .followed, subject: .you, actors: [actor], actorCount: 1, lastEventAt: date)
    }

    private func grew(_ stage: Seed.GrowthStage, at date: Date) -> MeadowNotification {
        MeadowNotification(kind: .grew(stage), subject: .seed(id: UUID(), title: "Nightcall"),
                           actors: [], actorCount: 0, lastEventAt: date)
    }

    private func trending(at date: Date) -> MeadowNotification {
        MeadowNotification(kind: .trending, subject: .seed(id: UUID(), title: "Nightcall"),
                           actors: [], actorCount: 0, lastEventAt: date)
    }
}
