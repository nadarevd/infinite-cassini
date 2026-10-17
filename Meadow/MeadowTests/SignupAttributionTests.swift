import XCTest
@testable import Meadow

/// The sign-up answer and invite codes (sheepjet 037). The code rules mirror
/// `meadow_normalize_referral_code`, and the answers' raw values are 037's
/// `signup_sources.source` check, so these pin both contracts.
@MainActor
final class SignupAttributionTests: XCTestCase {

    func testAnswersAreTheServersList() {
        XCTAssertEqual(HeardFrom.allCases.map(\.rawValue),
                       ["tiktok", "instagram", "x", "linkedin", "reddit",
                        "product_hunt", "friend", "seed", "press", "other"])
        XCTAssertEqual(HeardFrom.allCases.map(\.title).last, "Other")
    }

    func testChipsOfferEverythingButPress() {
        XCTAssertEqual(HeardFrom.choices.map(\.title),
                       ["TikTok", "Instagram", "X", "LinkedIn", "Reddit", "Product Hunt",
                        "A friend", "Saw a seed", "Other"])
        XCTAssertEqual(HeardFrom(rawValue: "press"), .press, "an old draft with Press still decodes")
    }

    func testCodeFormatIsShapeOnly() {
        XCTAssertEqual(SignupAttribution().codeFormat, .empty)
        XCTAssertEqual(SignupAttribution(inviteCode: "   ").codeFormat, .empty)
        XCTAssertEqual(SignupAttribution(inviteCode: "k7qm-2xpa").codeFormat, .wellFormed)
        XCTAssertEqual(SignupAttribution(inviteCode: "ZZZZZZZZ").codeFormat, .wellFormed,
                       "a code nobody owns still looks right: existence is never checked")
        XCTAssertEqual(SignupAttribution(inviteCode: "K7QM2XP").codeFormat, .malformed)
        XCTAssertEqual(SignupAttribution(inviteCode: "K7QM2XPU").codeFormat, .malformed)
    }

    func testCodesAreShownInTwoGroups() {
        XCTAssertEqual(SignupAttribution.grouped("K7QM2XPA"), "K7QM 2XPA")
        XCTAssertEqual(SignupAttribution.grouped("k7qm-2xpa"), "K7QM 2XPA")
        XCTAssertEqual(SignupAttribution.grouped("nope"), "nope")
    }

    func testCodesNormaliseAsTheServerDoes() {
        XCTAssertEqual(SignupAttribution.normalizedCode("abcd-efgh"), "ABCDEFGH")
        XCTAssertEqual(SignupAttribution.normalizedCode(" ab cd ef gh "), "ABCDEFGH")
        XCTAssertEqual(SignupAttribution.normalizedCode("DEMOCODE"), "DEM0C0DE", "O reads as zero")
        XCTAssertEqual(SignupAttribution.normalizedCode("iiiillll"), "11111111", "I and L read as one")
        XCTAssertNil(SignupAttribution.normalizedCode("ABCDEFG"), "seven characters")
        XCTAssertNil(SignupAttribution.normalizedCode("ABCDEFGHJ"), "nine characters")
        XCTAssertNil(SignupAttribution.normalizedCode("ABCDEFGU"), "U is not in the alphabet")
        XCTAssertNil(SignupAttribution.normalizedCode("code?!"))
        XCTAssertNil(SignupAttribution.normalizedCode(""))
    }

    func testDetailOnlyForOtherAndTidied() {
        var answer = SignupAttribution(heardFrom: .tiktok, detail: "ignored")
        XCTAssertNil(answer.sourceDetail)
        answer.heardFrom = .other
        answer.detail = "  a   poster\non King St "
        XCTAssertEqual(answer.sourceDetail, "a poster on King St")
        answer.detail = "   "
        XCTAssertNil(answer.sourceDetail)
        answer.detail = String(repeating: "a", count: 80)
        XCTAssertEqual(answer.sourceDetail?.count, SignupAttribution.detailLimit)
    }

    func testEmptyMeansNothingToSend() {
        XCTAssertTrue(SignupAttribution().isEmpty)
        XCTAssertTrue(SignupAttribution(inviteCode: "  ").isEmpty)
        XCTAssertFalse(SignupAttribution(heardFrom: .friend).isEmpty)
        XCTAssertFalse(SignupAttribution(inviteCode: "x").isEmpty, "a typo still gets an answer")
    }

    func testInviteLinkCarriesTheCodeAndTags() throws {
        let link = SignupAttribution.inviteLink(for: "ABCDEFGH")
        let parts = try XCTUnwrap(URLComponents(url: link, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.host, "plantasong.com")
        XCTAssertEqual(parts.path, "/beta")
        let query = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(query, ["ref": "ABCDEFGH", "utm_source": "invite", "utm_medium": "referral"])
    }

    func testInviteOutcomeWording() {
        XCTAssertEqual(AppModel.inviteOutcome(.success("ana")).text, "You joined on @ana's invite.")
        XCTAssertFalse(AppModel.inviteOutcome(.success("ana")).isError)
        XCTAssertTrue(AppModel.inviteOutcome(.success(nil)).isError)
        XCTAssertFalse(AppModel.inviteOutcome(.failure(MeadowBackendError.unsupported("x"))).isError,
                       "an older server is not the person's mistake")
        XCTAssertTrue(AppModel.inviteOutcome(.failure(BackendError.constraint(code: "MWG02", message: "own"))).isError)
    }

    func testMockRedeemsAsTheServerDoes() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("growth-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let backend = MockBackend(fileURL: file)

        let code = try await backend.myReferralCode()
        XCTAssertNotNil(SignupAttribution.normalizedCode(code), "the demo code is well formed")
        let again = try await backend.myReferralCode()
        XCTAssertEqual(again, code, "the code is stable")

        do {
            _ = try await backend.redeemReferralCode(code.lowercased())
            XCTFail("your own code is refused")
        } catch BackendError.constraint(let sqlstate, _) {
            XCTAssertEqual(sqlstate, "MWG02")
        }
        let unknown = try await backend.redeemReferralCode("nope")
        XCTAssertNil(unknown, "a malformed code matches nobody")
        let handle = try await backend.redeemReferralCode("ABCD-EFGH")
        XCTAssertNotNil(handle, "a friend's code names them")
        do {
            _ = try await backend.redeemReferralCode("ZZZZZZZZ")
            XCTFail("one referral per account")
        } catch BackendError.constraint(let sqlstate, _) {
            XCTAssertEqual(sqlstate, "MWG03")
        }
    }
}
