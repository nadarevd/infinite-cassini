import XCTest
@testable import Meadow

fileprivate let post = UUID()
fileprivate let seed = UUID()
fileprivate let ana = UUID()

/// Tests for remote push's pure parts: the token as the server stores it,
/// which APNs a build talks to, and where a tapped push goes. The payload
/// keys here are the ones `auth/src/push.js` sends (sheepjet, pinned by
/// `auth/test/push.test.js`).
final class RemotePushTests: XCTestCase {

    func testTokenHex() {
        check(RemotePush.hex(Data([0x00, 0x0f, 0xa0, 0xff])) == "000fa0ff",
              "every byte is two lowercase hex digits, leading zeros kept")
        let token = Data((0..<32).map { UInt8($0 * 7 % 256) })
        let hex = RemotePush.hex(token)
        check(hex.count == 64, "a 32-byte token is 64 characters")
        check(hex.allSatisfy { "0123456789abcdef".contains($0) }, "and matches the server's check")
        check(RemotePush.hex(Data()) == "", "no bytes, no characters")
    }

    func testEnvironment() {
        check(RemotePush.environment(isDebug: true) == .sandbox, "a debug build is on the APNs sandbox")
        check(RemotePush.environment(isDebug: false) == .production, "TestFlight and the App Store are production")
        check(RemotePush.Environment.sandbox.rawValue == "sandbox"
              && RemotePush.Environment.production.rawValue == "production",
              "spelled as the server's check spells them")
        check(RemotePush.current == .sandbox, "tests run a debug build")
    }

    func testRouting() {
        let like = RemotePush.notification(from: ["kind": "liked", "subject_kind": "post",
                                                  "subject_id": post.uuidString, "actor_id": ana.uuidString,
                                                  "actor_name": "Ana"])
        check(like?.kind == .liked, "a like is a like")
        check(like.flatMap { NotificationDestination.of($0, post: nil) } == .resolvePost(post),
              "a like opens its post, fetched first")

        let follow = RemotePush.notification(from: ["kind": "followed", "subject_kind": "you",
                                                    "actor_id": ana.uuidString, "actor_name": "Ana"])
        check(follow.flatMap { NotificationDestination.of($0, post: nil) } == .profile(ana),
              "a follow opens the follower's profile")

        let picked = RemotePush.notification(from: ["kind": "pickedUp", "subject_kind": "seed",
                                                    "subject_id": seed.uuidString, "subject_title": "Clair de Lune",
                                                    "actor_id": ana.uuidString])
        check(picked.flatMap { NotificationDestination.of($0, post: nil) } == .seed(seed),
              "a pickup opens the seed")
        check(picked?.subject == .seed(id: seed, title: "Clair de Lune"), "named by its song")

        let grew = RemotePush.notification(from: ["kind": "grew.tree", "subject_kind": "seed",
                                                  "subject_id": seed.uuidString])
        check(grew?.kind == .grew(.tree) && grew?.actors.isEmpty == true, "a milestone has nobody in it")
        check(grew.flatMap { NotificationDestination.of($0, post: nil) } == .seed(seed), "and opens its seed")

        let comment = RemotePush.notification(from: ["kind": "commented", "subject_kind": "post",
                                                     "subject_id": post.uuidString, "actor_id": ana.uuidString])
        check(comment.flatMap { NotificationDestination.of($0, post: nil) } == .resolvePost(post),
              "a comment opens its post")
    }

    func testNotAMeadowPush() {
        check(RemotePush.notification(from: [:]) == nil, "a local notification with no keys is not routed")
        check(RemotePush.notification(from: ["seedID": seed.uuidString, "title": "x"]) == nil,
              "auto-plant's receipt is not routed")
        check(RemotePush.notification(from: ["kind": "mentioned", "subject_kind": "post",
                                             "subject_id": post.uuidString]) == nil,
              "a kind this build does not know is ignored, as in the inbox")
        check(RemotePush.notification(from: ["kind": "liked", "subject_kind": "post"]) == nil,
              "a post with no id goes nowhere")
        check(RemotePush.notification(from: ["kind": "liked", "subject_kind": "post",
                                             "subject_id": "not-a-uuid"]) == nil,
              "nor one with a broken id")
    }

    func testWireSpellingsRoundTrip() {
        let kinds: [MeadowNotification.Kind] = [.liked, .commented, .reposted, .followed, .pickedUp, .trending,
                                                .grew(.sprout), .grew(.bloom), .grew(.tree)]
        for kind in kinds {
            check(MeadowNotification.Kind(key: kind.key) == kind, "\(kind.key) reads back as itself")
        }
    }
}
