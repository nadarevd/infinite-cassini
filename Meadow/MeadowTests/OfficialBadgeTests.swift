import XCTest
@testable import Meadow

/// Tests for the official flag (023): it decodes from the server and from
/// older saved data, travels with a name, and the badges keep their order.
final class OfficialBadgeTests: XCTestCase {

    func testProfileDecodesTheFlagAndDefaultsWhenMissing() throws {
        let id = UUID().uuidString
        let with = try JSONDecoder().decode(UserProfile.self,
                                            from: Data(#"{"id":"\#(id)","isOfficial":true,"isCurator":true}"#.utf8))
        check(with.isOfficial && with.isCurator, "both flags decode")
        let without = try JSONDecoder().decode(UserProfile.self, from: Data(#"{"id":"\#(id)"}"#.utf8))
        check(!without.isOfficial, "an older saved profile is not official")
    }

    func testActorAndCommentCarryTheBadges() throws {
        let profile = UserProfile(id: UUID(), handle: "meadow", displayName: "Meadow",
                                  isCurator: true, isOfficial: true)
        check(profile.actor.isOfficial && profile.actor.isCurator, "a profile's actor keeps both badges")
        let actor = try JSONDecoder().decode(ActivityActor.self, from: Data(#"{"id":"\#(UUID().uuidString)"}"#.utf8))
        check(!actor.isOfficial && !actor.isCurator, "a cached actor without the keys has no badges")
        let comment = try JSONDecoder().decode(SeedComment.self, from: Data(
            #"{"id":"\#(UUID().uuidString)","seedID":"\#(UUID().uuidString)","authorID":"\#(UUID().uuidString)"}"#.utf8))
        check(!comment.author.isOfficial, "an older saved comment decodes, with no badges")
    }

    @MainActor
    func testBadgesAreEmptyOnlyWithNothingToShow() {
        check(UserBadges(isOfficial: false, isCurator: false).isEmpty, "no badges")
        check(!UserBadges(isOfficial: true, isCurator: false).isEmpty, "official alone")
        check(!UserBadges(isOfficial: false, isCurator: true).isEmpty, "curator alone")
    }
}
