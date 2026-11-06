import Foundation
import Observation

/// Where the backend lives. Empty `apiURL` keeps the app on the mock.
///
/// Public HTTPS through the Cloudflare tunnel on sheepjet. The containers bind
/// to loopback only, so these hostnames are the sole way in — there is no LAN
/// address to fall back to, and no App Transport Security exception.
enum APIConfig {
    /// PostgREST.
    static let apiURL = "https://meadow-api.sheepjet.net"
    /// Better Auth + profile media.
    static let authURL = "https://meadow-auth.sheepjet.net"
    /// Where a person lands from an email: the password-reset page and the
    /// legal pages. A real domain rather than the service hostname, because
    /// this one is read by people.
    static let webURL = "https://plantasong.com"

    static var isConfigured: Bool { !apiURL.isEmpty && !authURL.isEmpty }
}

/// Identity, independent of whichever backend stores the data.
@MainActor
protocol MeadowAuth: AnyObject {
    var userID: UUID? { get }
    var isSignedIn: Bool { get }

    func restore() async
    /// Whether sign-up produced a session, or is waiting on a confirmed email.
    @discardableResult
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpOutcome
    func signIn(email: String, password: String) async throws
    /// Native Sign in with Apple: the identity token from `ASAuthorizationController`.
    func signInWithApple(identityToken: String, fullName: String?) async throws
    func signOut() async
    /// Starts a password reset. Succeeds whether or not the address has an
    /// account — telling the caller which would make this an oracle for
    /// finding out who is registered.
    func requestPasswordReset(email: String) async throws
    /// Sends the confirmation email again, for somebody who never got the first.
    func resendVerification(email: String) async throws
    /// Whether an address already has an account, and how it signs in. Never
    /// throws: anything short of a clear answer is `.unknown`, and sign-up
    /// itself stays the real gate.
    func emailStatus(_ email: String) async -> EmailStatus
    /// Irreversibly deletes the account and everything attached to it.
    /// An account that signed in with Apple needs a fresh authorization code
    /// so the server can revoke the grant; without one this throws
    /// `AuthError.needsAppleAuthorization`.
    func deleteAccount(appleAuthorizationCode: String?) async throws

    /// A short-lived PostgREST bearer token, refreshed as needed.
    func postgrestToken() async throws -> String
    /// Forgets the cached token, after the data API refused it (401), so the
    /// next `postgrestToken()` mints a new one.
    func invalidateToken()
    /// Uploads profile media and returns the URL other devices can resolve.
    func uploadMedia(_ data: Data, kind: ProfileMediaKind, mimeType: String) async throws -> URL
    /// Songs from the Apple Music catalogue, searched by the server with its
    /// own key, so nobody is asked for MusicKit permission. Throws when signed
    /// out or when the server cannot answer; callers fall back to iTunes.
    func searchCatalog(_ term: String, storefront: String) async throws -> [MusicTrack]
    /// Hands a StoreKit transaction's JWS to the server, which verifies it
    /// against Apple's root certificate and answers your Meadow+ membership.
    func syncPlus(jws: String) async throws -> PlusMembership
}

/// What happened after a sign-up.
///
/// Two outcomes, both successful. Collapsing them into one is what turns
/// "check your email" into an error message.
enum SignUpOutcome: Sendable {
    /// Signed in and ready.
    case signedIn
    /// The account exists; a confirmation email has to be opened first.
    case needsVerification
}

/// What the server knows about an address before an account is made for it.
enum EmailStatus: Equatable, Sendable {
    /// How the existing account signs in, which decides what to offer instead.
    /// `blocked` is not an account at all: the server refuses the address
    /// for sign-up, so there is nothing to log in to either.
    enum Method: String, Sendable { case apple, email, blocked }

    case available
    case taken(Method)
    /// No answer: offline, rate-limited, or a server that predates
    /// `/email-status` (a 404). Treated as "go on" — refusing an address
    /// because a check could not run would strand somebody on the account
    /// step, and Better Auth refuses a real duplicate at the end anyway.
    case unknown

    /// The `/email-status` answer. A method this build does not know is read
    /// as `email`, the advice that is right for most accounts, so a newer
    /// server never breaks the check.
    static func from(available: Bool, method: String?) -> EmailStatus {
        available ? .available : .taken(Method(rawValue: method ?? "") ?? .email)
    }
}

enum AuthError: LocalizedError {
    case notConfigured
    case notSignedIn
    /// The auth service looked at the stored session and refused it (HTTP
    /// 401). The only error that means "sign in again"; everything else is
    /// the network or a server having a bad moment.
    case sessionRejected
    /// Deleting an Apple account needs Apple to confirm first (HTTP 428).
    case needsAppleAuthorization
    /// Sign-up refused the address (HTTP 403, code EMAIL_BLOCKED). Mapped to
    /// Meadow's own wording so debug builds show the same sentence.
    case emailBlocked
    /// Sign-up's schema refused the address ("[body.email] invalid email
    /// address"). The client checks first with `EmailAddress`; this is the
    /// backstop for anything the two ever disagree on.
    case invalidEmail
    case server(String)
    /// Any other refusal from the auth service. The status and code are kept
    /// apart from the wording so `FriendlyError` can choose what a person
    /// reads; `detail` is the server's own words, for logs.
    case http(status: Int, code: String?, detail: String)

    static let emailBlockedMessage = "This email can't be used to create an account."

    /// The auth service's error codes that Meadow words itself.
    static func known(code: String?, message: String? = nil) -> AuthError? {
        if code == "EMAIL_BLOCKED" { return .emailBlocked }
        // "Invalid email or password" also contains "invalid email": a wrong
        // password read as a bad address. Only zod's own wording counts.
        if code == "INVALID_EMAIL_OR_PASSWORD" { return nil }
        if code == "INVALID_EMAIL" || message?.localizedCaseInsensitiveContains("invalid email address") == true {
            return .invalidEmail
        }
        return nil
    }

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "No backend configured. Fill in APIConfig."
        case .notSignedIn:   return "You need to sign in first."
        case .sessionRejected: return "Your session has ended. Sign in again."
        case .needsAppleAuthorization: return "Confirm with Apple to delete this account."
        case .emailBlocked: return Self.emailBlockedMessage
        case .invalidEmail: return EmailAddress.invalidMessage
        case .server(let m): return m
        case .http(_, _, let detail):
            return FriendlyError.copy(for: self, context: .signUp) ?? detail
        }
    }
}

/// Talks to the self-hosted Better Auth service.
///
/// Two tokens are in play and they are not interchangeable: a long-lived
/// *session* token (Keychain, proves who you are to the auth service) and a
/// short-lived *PostgREST* JWT minted from it (sent to the data API, carries
/// the claims RLS reads). Only the session token is persisted.
@MainActor
@Observable
final class BetterAuthClient: MeadowAuth {

    private(set) var userID: UUID?
    var isSignedIn: Bool { session != nil && userID != nil }

    private var session: String? {
        didSet {
            if let session { Keychain.set(session, for: Self.sessionKey) }
            else { Keychain.remove(Self.sessionKey) }
        }
    }

    private var cachedToken: String?
    private var cachedTokenExpiry: Date = .distantPast

    private let authURL: URL
    private static let sessionKey = "meadow.session"

    /// A session that never touches the cookie jar.
    ///
    /// This is not a nicety. `URLSession.shared` stores and replays cookies
    /// automatically, and Better Auth's origin check only fires on requests
    /// that carry one:
    ///
    ///     const useCookies = headers.has("cookie");
    ///     if (!(forceValidate || useCookies)) return;
    ///     if (!originHeader) throw MISSING_OR_NULL_ORIGIN
    ///
    /// So sign-up succeeded, its response set a session cookie, and every
    /// request after that was replayed with the cookie and rejected 403 —
    /// because a native app sends no `Origin` header and never should.
    ///
    /// Meadow authenticates with a bearer token from the Keychain. It has no
    /// use for cookies, so it stops accepting them entirely rather than asking
    /// the server to relax a check that protects real browsers.
    private static let network: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        // Short idle timeout so sign-in fails fast on a dead network; the
        // resource limit leaves room for a video upload on a slow one.
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()

    init() throws {
        guard APIConfig.isConfigured, let url = URL(string: APIConfig.authURL) else {
            throw AuthError.notConfigured
        }
        authURL = url
        session = Keychain.get(Self.sessionKey)
    }

    // MARK: - Session lifecycle

    func restore() async {
        guard session != nil else { return }
        // Sign out only when the server says the session is no good. Offline,
        // a timeout, a 5xx or a tunnel outage all used to land here too, and
        // logged people out for opening the app on the subway; the session
        // stays, and the next request tries again.
        do { _ = try await postgrestToken() } catch AuthError.sessionRejected { await signOut() } catch {}
    }

    /// Signs up, and reports whether the account is usable yet.
    ///
    /// With `requireEmailVerification` on, a successful sign-up returns
    /// `"token": null` — the account exists but has no session until the
    /// address is confirmed. That is not an error, and treating it as one made
    /// a working sign-up read as "the data couldn't be read".
    @discardableResult
    func signUp(email: String, password: String, displayName: String) async throws -> SignUpOutcome {
        try await authenticate(path: "sign-up/email", payload: [
            "email": email, "password": password, "name": displayName,
        ])
    }

    func signIn(email: String, password: String) async throws {
        try await authenticate(path: "sign-in/email", payload: [
            "email": email, "password": password,
        ])
    }

    func signInWithApple(identityToken: String, fullName: String?) async throws {
        var payload: [String: Any] = [
            "provider": "apple",
            "idToken": ["token": identityToken],
        ]
        if let fullName { payload["name"] = fullName }
        try await authenticate(path: "sign-in/social", payload: payload)
    }

    /// `request-password-reset`, not `forget-password` — Better Auth 1.4 dropped
    /// the older name, and calling it returns a bare 404 that looks exactly
    /// like the server being down.
    ///
    /// No `redirectTo`: the server's own `sendResetPassword` builds the link
    /// from `PUBLIC_WEB_URL`, and passing one here only adds a value Better
    /// Auth has to validate against its trusted origins — which is a 403 the
    /// day the domain changes and nobody remembers this line exists.
    func requestPasswordReset(email: String) async throws {
        try await post(path: "request-password-reset", payload: ["email": email])
    }

    func resendVerification(email: String) async throws {
        try await post(path: "send-verification-email", payload: ["email": email])
    }

    func emailStatus(_ email: String) async -> EmailStatus {
        var request = URLRequest(url: authURL.appending(path: "email-status"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Short: this runs while somebody types, and a slow answer is worth
        // less than no answer — the final sign-up decides either way.
        request.timeoutInterval = 8
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let body = try? JSONSerialization.data(withJSONObject: ["email": address]),
              let (data, response) = try? await Self.network.upload(for: request, from: body),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let available = json["available"] as? Bool
        else { return .unknown }
        return .from(available: available, method: json["method"] as? String)
    }

    /// Better Auth's refusal of a sign-up for an address that already has an
    /// account (422, USER_ALREADY_EXISTS_USE_ANOTHER_EMAIL). There is no typed
    /// error to match, so the wording is the signal, as with verification.
    static func isAlreadyRegistered(_ error: Error) -> Bool {
        if case AuthError.http(_, let code, let detail) = error {
            return code?.uppercased().hasPrefix("USER_ALREADY_EXISTS") == true
                || detail.lowercased().contains("already exists")
        }
        let text = error.localizedDescription.lowercased()
        return text.contains("already exists") || text.contains("user_already_exists")
    }

    /// A POST that returns nothing worth reading — only whether it worked.
    private func post(path: String, payload: [String: Any]) async throws {
        var request = URLRequest(url: authURL.appending(path: "api/auth/\(path)"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await Self.network.data(for: request)
        try Self.check(response, data)
    }

    func signOut() async {
        if let session {
            var request = URLRequest(url: authURL.appending(path: "api/auth/sign-out"))
            request.httpMethod = "POST"
            request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
            _ = try? await Self.network.data(for: request)
        }
        session = nil
        userID = nil
        invalidateToken()
    }

    /// App Store Guideline 5.1.1(v): an app that creates accounts must let the
    /// user destroy one. The server cascades every seed, like and comment.
    func deleteAccount(appleAuthorizationCode: String?) async throws {
        guard let session else { throw AuthError.notSignedIn }

        var request = URLRequest(url: authURL.appending(path: "account"))
        request.httpMethod = "DELETE"
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        if let appleAuthorizationCode {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(
                withJSONObject: ["appleAuthorizationCode": appleAuthorizationCode])
        }

        let (data, response) = try await Self.network.data(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 428 {
            throw AuthError.needsAppleAuthorization
        }
        try Self.check(response, data)

        // Only clear locally once the server confirms, so a failed delete
        // doesn't strand someone signed out of an account that still exists.
        self.session = nil
        userID = nil
        invalidateToken()
    }

    @discardableResult
    private func authenticate(path: String, payload: [String: Any]) async throws -> SignUpOutcome {
        var request = URLRequest(url: authURL.appending(path: "api/auth/\(path)"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await Self.network.data(for: request)
        try Self.check(response, data)

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AuthError.server("The server didn't return a usable response.")
        }

        guard let token = json["token"] as? String else {
            // A 2xx with a null token means the account was created and is
            // waiting on a confirmation email. The alternative reading — that
            // the server failed — is wrong, and the account already exists, so
            // retrying would collide on the email.
            if let user = json["user"] as? [String: Any],
               (user["emailVerified"] as? Bool) == false {
                return .needsVerification
            }
            throw AuthError.server("The server didn't return a session token.")
        }

        session = token
        invalidateToken()
        _ = try await postgrestToken()   // also resolves userID
        return .signedIn
    }

    // MARK: - PostgREST token

    func postgrestToken() async throws -> String {
        guard let session else { throw AuthError.notSignedIn }
        // Refresh a minute early so a request can't die mid-flight.
        if let cachedToken, cachedTokenExpiry > Date.now.addingTimeInterval(60) {
            return cachedToken
        }
        // One mint at a time: a map fix fires nearby, nearest, areas and
        // reveals together, and each used to mint its own token.
        if let minting { return try await minting.value }
        let mint = Task { try await mintToken(session: session) }
        minting = mint
        defer { if minting == mint { minting = nil } }
        return try await mint.value
    }

    func invalidateToken() {
        cachedToken = nil
        cachedTokenExpiry = .distantPast
        minting = nil
    }

    private var minting: Task<String, Error>?

    private func mintToken(session: String) async throws -> String {
        var request = URLRequest(url: authURL.appending(path: "token"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        // The launch screen waits on this (`restore`). A tiny answer, so a
        // short limit; a failure keeps the session and the app opens.
        request.timeoutInterval = 10

        let (data, response) = try await Self.network.data(for: request)
        // 401 alone means the stored session was refused. A 403 can come from
        // a proxy or CDN in the way, and says nothing about the session.
        if (response as? HTTPURLResponse)?.statusCode == 401 { throw AuthError.sessionRejected }
        try Self.check(response, data)

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = json["token"] as? String,
              let idString = json["userId"] as? String,
              let id = UUID(uuidString: idString) else {
            throw AuthError.server("The server didn't return a usable token.")
        }
        // Signed out (or into another account) while this was in flight: the
        // token belongs to a session that no longer exists here.
        guard self.session == session else { throw AuthError.notSignedIn }
        let ttl = json["expiresIn"] as? Double ?? 3600
        cachedToken = token
        cachedTokenExpiry = .now.addingTimeInterval(ttl)
        userID = id
        return token
    }

    // MARK: - Media

    func uploadMedia(_ data: Data, kind: ProfileMediaKind, mimeType: String) async throws -> URL {
        guard let session else { throw AuthError.notSignedIn }

        let boundary = "meadow-\(UUID().uuidString)"
        var body = Data()
        func append(_ string: String) { body.append(Data(string.utf8)) }

        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"kind\"\r\n\r\n\(kind.rawValue)\r\n")
        append("--\(boundary)\r\n")
        // The extension follows the declared type, not the kind: the server
        // picks how to serve a file back from it, and an .mp4 announced as
        // .jpg comes back as image/jpeg and simply will not play.
        let ext = mimeType.hasPrefix("video/") ? (mimeType.contains("quicktime") ? "mov" : "mp4") : "jpg"
        append("Content-Disposition: form-data; name=\"file\"; filename=\"\(kind.rawValue).\(ext)\"\r\n")
        append("Content-Type: \(mimeType)\r\n\r\n")
        body.append(data)
        append("\r\n--\(boundary)--\r\n")

        var request = URLRequest(url: authURL.appending(path: "media"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let (responseData, response) = try await Self.network.data(for: request)
        try Self.check(response, responseData)

        guard let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              let urlString = json["url"] as? String,
              let url = URL(string: urlString) else {
            throw AuthError.server("Upload succeeded but returned no URL.")
        }
        return url
    }

    /// Uploads a file from disk with progress, for video.
    ///
    /// `uploadMedia` builds the whole multipart body in memory and sends it
    /// with `data(for:)`: fine for a 300 KB photo, wrong for a 20 MB movie on
    /// a phone. This streams the body from a temporary file through an upload
    /// task, so memory stays flat and `progress` can drive a real bar.
    /// Cancelling the calling task cancels the upload.
    func uploadMediaFile(at fileURL: URL,
                         kind: ProfileMediaKind,
                         mimeType: String,
                         progress: @escaping @Sendable (Double) -> Void) async throws -> URL {
        guard let session else { throw AuthError.notSignedIn }

        let boundary = "meadow-\(UUID().uuidString)"
        let body = try await Task.detached(priority: .userInitiated) {
            try MultipartFileBody.write(file: fileURL, kind: kind.rawValue,
                                        mimeType: mimeType, boundary: boundary)
        }.value
        defer { try? FileManager.default.removeItem(at: body) }
        try Task.checkCancellation()

        var request = URLRequest(url: authURL.appending(path: "media"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        let (responseData, response) = try await Self.uploadNetwork.upload(
            for: request, fromFile: body, delegate: UploadProgressDelegate(progress))
        try Self.check(response, responseData)

        guard let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              let urlString = json["url"] as? String,
              let url = URL(string: urlString) else {
            throw AuthError.server("Upload succeeded but returned no URL.")
        }
        progress(1)
        return url
    }

    /// Same cookie rules as `network`, with room for a video on a slow link.
    ///
    /// The idle timeout stays at 15 seconds so a dead connection still fails
    /// fast. The total is 300 seconds instead of 120: a 30 MB upload at
    /// 1 Mbit/s (one bar of LTE) takes about four minutes, and the shared
    /// 120 second budget is not enough for that.
    private static let uploadNetwork: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 300
        return URLSession(configuration: configuration)
    }()

    // MARK: - Catalogue search

    func searchCatalog(_ term: String, storefront: String) async throws -> [MusicTrack] {
        guard let session else { throw AuthError.notSignedIn }
        var components = URLComponents(url: authURL.appending(path: "music/search"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "term", value: term),
                                  URLQueryItem(name: "storefront", value: storefront)]
        guard let url = components?.url else { throw MusicCatalogError.badResponse }
        // No timeout of its own: an idle timeout lets a trickling server run
        // long. The caller's total deadline cancels it (ITunesCatalog.serverFirst).
        var request = URLRequest(url: url)
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await Self.network.data(for: request)
        try Self.check(response, data)
        return try JSONDecoder().decode(CatalogSearchResponse.self, from: data).tracks
    }

    // MARK: - Meadow+

    func syncPlus(jws: String) async throws -> PlusMembership {
        guard let session else { throw AuthError.notSignedIn }
        var request = URLRequest(url: authURL.appending(path: MeadowPlusContract.syncPath))
        request.httpMethod = "POST"
        request.setValue("Bearer \(session)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["signed_transaction": jws])
        let (data, response) = try await Self.network.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // A server without the route yet: the purchase stands on StoreKit
        // until it has one, so this is not an error the person should see.
        if status == 404 { throw MeadowBackendError.unsupported(MeadowPlusContract.syncPath) }
        // A refusal the server names: this Apple subscription is tied to
        // another Meadow account, or it is a test purchase this account may
        // not use. Any other 4xx is a plain failure.
        if let refusal = PlusSyncError.refusal(status: status, body: data) { throw refusal }
        try Self.check(response, data)
        return try PostgRESTBackend.serverDecoder().decode(PlusMembership.self, from: data)
    }

    private struct CatalogSearchResponse: Decodable {
        let tracks: [MusicTrack]
    }

    private static func check(_ response: URLResponse, _ data: Data) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            // Better Auth returns { message } / { error }; fall back to raw text.
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            if let known = AuthError.known(code: json?["code"] as? String,
                                             message: json?["message"] as? String) { throw known }
            let detail = (json?["message"] as? String)
                ?? (json?["error"] as? String)
                ?? String(data: data, encoding: .utf8)?.prefix(160).trimmingCharacters(in: .whitespacesAndNewlines)
                ?? ""

            // The status and the responder are part of the error, not context
            // to be guessed at later. A bare message like "Missing or null
            // origin" is unattributable: it could be the API, a CDN, or a
            // corporate proxy. `via` names whichever middlebox answered. It
            // goes in the detail, which is logged, never shown.
            let host = http.url?.host() ?? "unknown host"
            let via = (http.value(forHTTPHeaderField: "Server")
                        ?? http.value(forHTTPHeaderField: "server"))
                        .map { " via \($0)" } ?? ""
            throw AuthError.http(status: http.statusCode,
                                 code: json?["code"] as? String,
                                 detail: "\(detail) (HTTP \(http.statusCode) from \(host)\(via))")
        }
    }
}

/// Reports bytes sent for one upload task.
private final class UploadProgressDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    private let progress: @Sendable (Double) -> Void

    init(_ progress: @escaping @Sendable (Double) -> Void) {
        self.progress = progress
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        // Held just short of 1: the bytes are out, but the server has not yet
        // said it kept them. `uploadMediaFile` reports 1 once it has.
        progress(min(Double(totalBytesSent) / Double(totalBytesExpectedToSend), 0.99))
    }
}

/// A multipart/form-data body written to disk, so a movie is copied in
/// chunks instead of loaded whole.
enum MultipartFileBody {
    static func write(file: URL, kind: String, mimeType: String, boundary: String) throws -> URL {
        let ext = mimeType.hasPrefix("video/") ? (mimeType.contains("quicktime") ? "mov" : "mp4") : "jpg"
        let head = "--\(boundary)\r\n"
            + "Content-Disposition: form-data; name=\"kind\"\r\n\r\n\(kind)\r\n"
            + "--\(boundary)\r\n"
            + "Content-Disposition: form-data; name=\"file\"; filename=\"\(kind).\(ext)\"\r\n"
            + "Content-Type: \(mimeType)\r\n\r\n"
        let tail = "\r\n--\(boundary)--\r\n"

        let output = URL.temporaryDirectory.appending(path: "meadow-upload-\(UUID().uuidString).multipart")
        FileManager.default.createFile(atPath: output.path, contents: nil)
        let writer = try FileHandle(forWritingTo: output)
        defer { try? writer.close() }
        let reader = try FileHandle(forReadingFrom: file)
        defer { try? reader.close() }

        try writer.write(contentsOf: Data(head.utf8))
        while let chunk = try reader.read(upToCount: 1 << 20), !chunk.isEmpty {
            try writer.write(contentsOf: chunk)
        }
        try writer.write(contentsOf: Data(tail.utf8))
        return output
    }
}
