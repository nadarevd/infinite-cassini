import Foundation

/// One PostgREST request with the freshest token the app can get, retried
/// once when the data API says the token is no good.
///
/// The audit of 2026-10-15 found 183 map fetches in 72 hours refused as
/// `permission denied for function nearby_seeds_v3`: signed-in people whose
/// token had expired, or whose token mint had failed on a flaky network, so
/// the request went out with no `Authorization` header and ran as `anon`.
/// Both now end the same way: a signed-in request never goes out anonymous,
/// and a 401 (PostgREST's answer to an expired JWT, and to `anon` lacking a
/// grant) mints a new token and tries exactly once more.
enum AuthorizedRequest {
    /// Waits before minting again after a failed mint (offline, a timeout, a
    /// tunnel hiccup). Two short tries; past them the caller's own retry or
    /// the next fix asks again.
    static let mintRetryDelays: [Duration] = [.milliseconds(400), .milliseconds(1200)]

    /// - Parameters:
    ///   - signedIn: Signed out, the request goes out as `anon`, once.
    ///   - token: A bearer token; `true` asks for a new one, not the cache.
    ///   - attempt: Sends with the given bearer and returns the response
    ///     with its HTTP status, without throwing on a non-2xx status.
    static func send<Response>(
        signedIn: Bool,
        token: (_ forceRefresh: Bool) async throws -> String,
        sleep: (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        attempt: (_ bearer: String?) async throws -> (response: Response, status: Int)
    ) async throws -> Response {
        guard signedIn else { return try await attempt(nil).response }
        let first = try await attempt(try await mint(token, forceRefresh: false, sleep: sleep))
        guard first.status == 401 else { return first.response }
        return try await attempt(try await mint(token, forceRefresh: true, sleep: sleep)).response
    }

    private static func mint(_ token: (Bool) async throws -> String, forceRefresh: Bool,
                             sleep: (Duration) async -> Void) async throws -> String {
        var delays = mintRetryDelays[...]
        while true {
            do {
                return try await token(forceRefresh)
            } catch AuthError.sessionRejected {
                // The session itself is gone: no wait will mint a token.
                throw AuthError.sessionRejected
            } catch {
                guard let delay = delays.popFirst() else { throw error }
                await sleep(delay)
            }
        }
    }
}
