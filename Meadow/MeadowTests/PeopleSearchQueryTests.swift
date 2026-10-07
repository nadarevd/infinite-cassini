import XCTest
@testable import Meadow

/// What a typed people search becomes before it reaches PostgREST.
final class PeopleSearchQueryTests: XCTestCase {

    func testTerm() {
        check(PeopleSearchQuery.term("@OliviaPebler") == "oliviapebler", "@ dropped, case folded")
        check(PeopleSearchQuery.term("  Olivia   Pebler ") == "olivia pebler", "spaces collapsed")
        check(PeopleSearchQuery.term("a,b(c).d*e") == "a b c d e", "PostgREST syntax and wildcards removed")
        check(PeopleSearchQuery.term("olivia_p") == "olivia_p", "underscore kept, handles have them")
        check(PeopleSearchQuery.term("@ ,()") == nil, "nothing searchable is nil")
    }

    func testFilters() {
        check(PeopleSearchQuery.orFilter(for: "dr dre") == "(handle.ilike.*dr*dre*,display_name.ilike.*dr*dre*)",
              "words match in order with anything between")
        check(PeopleSearchQuery.literalPattern("olivia_p") == "olivia\\_p", "an exact handle check escapes _")
    }

    func testRanking() {
        let people = [actor("a", "olivia_pebler_fan", "Fan"), actor("b", "xyz", "Olivia Pebler"),
                      actor("c", "oliviapebler", "Olivia"), actor("d", "the_oliviapebler", "Other")]
        check(PeopleSearchQuery.ranked(people, for: "oliviapebler").map(\.handle)
              == ["oliviapebler", "olivia_pebler_fan", "xyz", "the_oliviapebler"],
              "exact handle first, then the rest in arrival order")
        check(PeopleSearchQuery.ranked(people, for: "olivia pebler").first?.handle == "oliviapebler",
              "a name typed with a space still finds the handle first")
    }

    private func actor(_ id: String, _ handle: String, _ name: String) -> ActivityActor {
        ActivityActor(id: UUID(), displayName: name, handle: handle, avatarURL: nil)
    }
}
