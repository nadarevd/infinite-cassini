import XCTest
@testable import Meadow

/// The signup identity policy: name cleaning, handle normalization, limits.
final class SignupIdentityTests: XCTestCase {

    func testNameAndHandleNormalization() {
        check(SignupIdentity.cleanName(" \n Alex Morgan \t") == "Alex Morgan", "name trimming")
        check(SignupIdentity.suggestedHandle(from: "Alex Morgan") == "alexmorgan", "name suggestion")
        check(SignupIdentity.suggestedHandle(from: "Björk Guðmundsdóttir").hasPrefix("björk"), "Unicode names")
        check(SignupIdentity.normalizedHandle("@ALex_99! 🎵") == "alex_99", "handle filtering")
        check(SignupIdentity.normalizedHandle(String(repeating: "a", count: 50)).count == 20, "handle limit")
    }

    func testValidity() {
        check(!SignupIdentity.isValid(name: " \n", handle: "alex"), "whitespace-only name")
        check(!SignupIdentity.isValid(name: "Alex", handle: "al"), "short handle")
        check(!SignupIdentity.isValid(name: "Alex", handle: "Alex"), "non-normalized handle")
        check(!SignupIdentity.isValid(name: "Alex", handle: "alex smith"), "spaces in handle")
        check(!SignupIdentity.isValid(name: "Alex", handle: String(repeating: "a", count: 21)), "long handle")
        check(!SignupIdentity.isValid(name: String(repeating: "a", count: 51), handle: "alex"), "long name")
        check(SignupIdentity.isValid(name: "李 明", handle: "李明音楽"), "international identity")
        check(SignupIdentity.isValid(name: "Alex", handle: "alex_99"), "valid identity")
    }

    func testInitials() {
        check(SignupIdentity.initials(for: "  Alex   Morgan  ") == "AM", "initials")
        check(SignupIdentity.initials(for: "\n\t") == "", "empty initials")
        check(SignupIdentity.initials(for: "Alex\nMorgan") == "AM", "multiline initials")
        check(SignupIdentity.initials(for: "Björk") == "B", "single-name initials")
    }
}
