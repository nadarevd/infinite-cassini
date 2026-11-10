import XCTest
import CoreLocation
@testable import Meadow

/// Expired sign-ins (audit 2026-10-15): 183 map fetches in 72 h went out with
/// a lapsed or missing token and ran as `anon`. A signed-in request now never
/// goes out anonymous, and a 401 refreshes the token and retries once.
@MainActor
final class AuthorizedRequestTests: XCTestCase {

    private struct Run { var bearers: [String?] = []; var refreshes: [Bool] = []; var sleeps = 0 }

    private func run(signedIn: Bool = true, statuses: [Int], tokens: [Result<String, Error>]) async throws -> Run {
        var statuses = statuses[...]
        var tokens = tokens[...]
        var result = Run()
        _ = try await AuthorizedRequest.send(
            signedIn: signedIn,
            token: { fresh in
                result.refreshes.append(fresh)
                return try (tokens.popFirst() ?? .failure(URLError(.notConnectedToInternet))).get()
            },
            sleep: { _ in result.sleeps += 1 },
            attempt: { bearer in
                result.bearers.append(bearer)
                return ((), statuses.popFirst() ?? 200)
            })
        return result
    }

    func testSignedOutGoesOutOnceAsAnon() async throws {
        let result = try await run(signedIn: false, statuses: [401], tokens: [])
        XCTAssertEqual(result.bearers, [nil])
        XCTAssertEqual(result.refreshes, [])
    }

    func testAnExpiredTokenIsReplacedAndTheRequestSentOnceMore() async throws {
        let result = try await run(statuses: [401, 200], tokens: [.success("old"), .success("new")])
        XCTAssertEqual(result.bearers, ["old", "new"])
        XCTAssertEqual(result.refreshes, [false, true], "the retry asks for a new token, not the cache")
    }

    func testOnlyOneRetry() async throws {
        let result = try await run(statuses: [401, 401, 401], tokens: [.success("a"), .success("b"), .success("c")])
        XCTAssertEqual(result.bearers.count, 2)
    }

    func testAnOtherRefusalIsNotRetried() async throws {
        let result = try await run(statuses: [403], tokens: [.success("a")])
        XCTAssertEqual(result.bearers, ["a"])
    }

    func testAFailedMintWaitsAndTriesAgainRatherThanGoingAnonymous() async throws {
        let offline = URLError(.timedOut)
        let result = try await run(statuses: [200], tokens: [.failure(offline), .success("t")])
        XCTAssertEqual(result.bearers, ["t"])
        XCTAssertEqual(result.sleeps, 1)
    }

    func testAMintThatNeverWorksThrowsInsteadOfSendingAnonymous() async {
        do {
            _ = try await run(statuses: [200], tokens: [])
            XCTFail("expected the mint's error")
        } catch {
            XCTAssertTrue(error is URLError)
        }
    }

    func testARejectedSessionIsNotRetried() async {
        var sleeps = 0
        do {
            _ = try await AuthorizedRequest.send(
                signedIn: true, token: { _ in throw AuthError.sessionRejected },
                sleep: { _ in sleeps += 1 }, attempt: { _ in ((), 200) })
            XCTFail("expected sessionRejected")
        } catch AuthError.sessionRejected {
            XCTAssertEqual(sleeps, 0)
        } catch {
            XCTFail("\(error)")
        }
    }

    // MARK: - Through PostgRESTBackend

    func testTheBackendRefreshesOnA401AndSucceeds() async throws {
        let auth = FakeAuth()
        StubProtocol.reset([(401, #"{"code":"PGRST301","message":"JWT expired"}"#), (200, "[]")])
        let backend = try PostgRESTBackend(auth: auth, network: StubProtocol.session)
        _ = try await backend.request("rpc/nearby_seeds_v3", method: "POST", body: Data("{}".utf8))
        XCTAssertEqual(StubProtocol.seen.map { $0.value(forHTTPHeaderField: "Authorization") },
                       ["Bearer token-1", "Bearer token-2"])
        XCTAssertEqual(auth.invalidations, 1)
    }

    /// Sign-up double profile write (audit: 26 RLS refusals, 17 duplicate
    /// keys): the auth service is the only writer of the profile row, so
    /// the app's bootstrap sends nothing at all.
    func testBootstrapNeverWritesAProfile() async throws {
        StubProtocol.reset([])
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        await backend.bootstrap(around: CLLocationCoordinate2D(latitude: 43.6, longitude: -79.4), places: [])
        await backend.bootstrap(around: nil, places: [])
        XCTAssertTrue(StubProtocol.seen.isEmpty)
    }

    /// TestFlight, 2026-11-06: "You don't have permission to do that" on first
    /// open. Signed out, account-only RPCs went out as `anon` (49 refusals on
    /// 9 Nov alone). They must not leave the phone.
    func testSignedOutAccountOnlyCallsNeverReachTheNetwork() async throws {
        let auth = FakeAuth()
        auth.userID = nil
        StubProtocol.reset(Array(repeating: (200, "[]"), count: 10))
        let backend = try PostgRESTBackend(auth: auth, network: StubProtocol.session)
        for path in PostgRESTBackend.signedInOnly.sorted() {
            do {
                _ = try await backend.request(path, method: "POST", body: Data("{}".utf8))
                XCTFail("\(path) went out signed out")
            } catch BackendError.signedOut {
            } catch {
                XCTFail("\(path): \(error)")
            }
        }
        XCTAssertTrue(StubProtocol.seen.isEmpty)
    }

    func testSignedOutPublicReadsStillGoOut() async throws {
        let auth = FakeAuth()
        auth.userID = nil
        StubProtocol.reset([(200, "[]")])
        let backend = try PostgRESTBackend(auth: auth, network: StubProtocol.session)
        _ = try await backend.request("rpc/social_quests", method: "POST", body: Data("{}".utf8))
        XCTAssertEqual(StubProtocol.seen.count, 1)
        XCTAssertNil(StubProtocol.seen.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testTheBackendHoldsBackPositionCallsPastItsBudget() async throws {
        StubProtocol.reset(Array(repeating: (200, "[]"), count: 40))
        let backend = try PostgRESTBackend(auth: FakeAuth(), network: StubProtocol.session)
        var refused = 0
        for _ in 0..<20 {
            do {
                _ = try await backend.seedAreas(around: .init(latitude: 43.6, longitude: -79.4), radius: 500)
            } catch {
                if PositionBudget.isPaceRefusal(error) { refused += 1 }
            }
        }
        XCTAssertEqual(StubProtocol.seen.count, PositionBudget.Use.hint.ceiling.minute)
        XCTAssertEqual(refused, 20 - PositionBudget.Use.hint.ceiling.minute)
    }
}

@MainActor
final class FakeAuth: MeadowAuth {
    var userID: UUID? = UUID()
    var isSignedIn: Bool { userID != nil }
    private var minted = 0
    private var cached: String?
    var invalidations = 0

    func postgrestToken() async throws -> String {
        if let cached { return cached }
        minted += 1
        let token = "token-\(minted)"
        cached = token
        return token
    }
    func invalidateToken() { invalidations += 1; cached = nil }

    func restore() async {}
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpOutcome { .signedIn }
    func signIn(email: String, password: String) async throws {}
    func signInWithApple(identityToken: String, fullName: String?) async throws {}
    func signOut() async { userID = nil }
    func requestPasswordReset(email: String) async throws {}
    func resendVerification(email: String) async throws {}
    func emailStatus(_ email: String) async -> EmailStatus { .unknown }
    func deleteAccount(appleAuthorizationCode: String?) async throws {}
    func uploadMedia(_ data: Data, kind: ProfileMediaKind, mimeType: String) async throws -> URL {
        throw AuthError.notConfigured
    }
    func searchCatalog(_ term: String, storefront: String) async throws -> [MusicTrack] { [] }
    func syncPlus(jws: String) async throws -> PlusMembership { .free }
}

/// Answers every request from a queue of (status, body), and records them.
final class StubProtocol: URLProtocol {
    nonisolated(unsafe) static var answers: [(Int, String)] = []
    nonisolated(unsafe) static var seen: [URLRequest] = []
    private static let lock = NSLock()

    static func reset(_ answers: [(Int, String)]) {
        lock.withLock { self.answers = answers; seen = [] }
    }

    static var session: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: configuration)
    }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let (status, body) = Self.lock.withLock {
            Self.seen.append(request)
            return Self.answers.isEmpty ? (200, "[]") : Self.answers.removeFirst()
        }
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil,
                                             headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
