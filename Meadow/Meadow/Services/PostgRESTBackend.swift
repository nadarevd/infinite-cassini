import Foundation
import CoreLocation

/// PostgREST adapter for the self-hosted Meadow stack (Postgres + PostGIS +
/// PostgREST + Better Auth). No third-party SDK — plain URLSession.
///
/// Rows are filtered server-side by row-level security reading the JWT claims,
/// so this client never has to be trusted: a tampered request is refused by
/// Postgres, not by politeness here.
@MainActor
final class PostgRESTBackend: MeadowBackend {

    var currentUserID: UUID { auth.userID ?? Self.anonymousID }

    private let baseURL: URL
    private let auth: any MeadowAuth
    /// Internal so the extensions in other files can decode rows too.
    let decoder: JSONDecoder
    private let encoder: JSONEncoder
    /// Set once `nearby_seeds_v3` turned out to be missing (no 036), so the
    /// rest of the session goes straight to the old `nearby_seeds`.
    var lacksMysteryFunnel = false
    var mapsMysteries: Bool { !lacksMysteryFunnel }
    /// Spent by every RPC that runs `meadow_check_position`; see `PositionBudget`.
    private var positionBudget = PositionBudget()

    /// Stand-in id while signed out. Nothing writable accepts it — RLS compares
    /// the JWT's `sub` claim, and an anonymous request carries none.
    private static let anonymousID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    /// `network` is a parameter so tests can answer requests themselves.
    init(auth: any MeadowAuth, network: URLSession = PostgRESTBackend.network) throws {
        guard APIConfig.isConfigured, let url = URL(string: APIConfig.apiURL) else {
            throw BackendError.notConfigured(
                "No backend configured. Fill in APIConfig in MeadowAuth.swift, then deploy services/meadow on the server.")
        }
        baseURL = url
        self.auth = auth
        self.network = network

        decoder = Self.serverDecoder()
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    /// Postgres timestamps, with or without fractional seconds. Shared with
    /// the auth service's Meadow+ sync, which answers the same row.
    nonisolated static func serverDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { d in
            let raw = try d.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: raw) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: raw) ?? .now
        }
        return decoder
    }

    // MARK: - HTTP plumbing

    /// RPCs the server grants to `authenticated` only (checked against
    /// production's grants, 2026-11-10). The ones the 6-10 Nov logs showed
    /// refused as `anon`.
    nonisolated static let signedInOnly: Set<String> = [
        "rpc/nearby_seeds_v3", "rpc/garden_planted", "rpc/record_walk", "rpc/quest_board",
        "rpc/my_progress", "rpc/planting_allowance", "rpc/my_nameplates",
        "rpc/record_views", "rpc/post_view_counts", "rpc/set_post_quote", "rpc/post_reactors",
    ]

    /// Cookie-free, for the same reason `BetterAuthClient` is: the data API
    /// shares a parent domain with the auth service, so a session cookie set by
    /// one would be replayed by the other. Authentication here is the JWT in the
    /// Authorization header and nothing else.
    private let network: URLSession

    nonisolated static let network: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        // A stalled connection (a lift, a dead zone, captive Wi-Fi) fails in
        // seconds instead of the default minute, so every screen waiting on
        // the data API reaches its error and retry state instead of spinning.
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    /// `headers` overrides the defaults set below, which is how a caller asks
    /// for a different `Prefer` — `resolution=ignore-duplicates`, so blocking
    /// somebody twice succeeds instead of failing on the primary key.
    func request(_ path: String, method: String = "GET", query: [URLQueryItem] = [],
                         body: Data? = nil, headers: [String: String] = [:]) async throws -> Data {
        try await send(path, method: method, query: query, body: body, headers: headers).data
    }

    /// `request`, keeping the response, for the callers that read a header
    /// (an exact count arrives in `Content-Range`, not in the body).
    private func send(_ path: String, method: String = "GET", query: [URLQueryItem] = [],
                      body: Data? = nil, headers: [String: String] = [:]) async throws -> (data: Data, response: HTTPURLResponse) {
        // Standalone PostgREST serves tables at the root — there is no
        // `/rest/v1` prefix outside Supabase's gateway.
        guard var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false) else {
            throw BackendError.network("Something went wrong. Try again in a moment.")
        }
        if !query.isEmpty { components.queryItems = query }
        guard let url = components.url else {
            throw BackendError.network("Something went wrong. Try again in a moment.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")
        for (field, value) in headers { request.setValue(value, forHTTPHeaderField: field) }

        // Account-only functions are granted to `authenticated` alone; asked
        // for signed out (a location fix after the session ended, a load that
        // outran sign-in) they can only fail, as a toast. Not sent at all.
        if !auth.isSignedIn, Self.signedInOnly.contains(path) { throw BackendError.signedOut }

        let positionUse = PositionBudget.Use(path: path)
        if let positionUse, !positionBudget.take(positionUse) { throw PositionBudget.refusal }

        // Signed-out reads still work: PostgREST falls back to the `anon` role,
        // which RLS limits to public content. Signed in, never anonymous, and
        // an expired token is replaced and the request sent once more.
        let auth = auth, network = network
        let (data, response) = try await AuthorizedRequest.send(
            signedIn: auth.isSignedIn,
            token: { fresh in
                if fresh { auth.invalidateToken() }
                return try await auth.postgrestToken()
            },
            attempt: { bearer in
                var attempt = request
                if let bearer { attempt.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization") }
                let (data, response) = try await network.data(for: attempt)
                return ((data, response), (response as? HTTPURLResponse)?.statusCode ?? 0)
            })
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let detail = (json?["message"] as? String)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)"
            let code = json?["code"] as? String
            if positionUse != nil, let code { positionBudget.refused(code: code) }
            let message = Self.humanReadable(detail, code: code)
            // The code travels beside the message rather than inside it, so
            // callers that need to recognise a specific constraint still can.
            // The server's own text filter (048) refuses with the same
            // sentence the app uses, so both read as one rule.
            if code == ObjectionableText.serverCode { throw ObjectionableText.Refused() }
            if let code, !code.isEmpty {
                throw BackendError.constraint(code: code, message: message)
            }
            throw BackendError.network(message)
        }
        if positionUse != nil { positionBudget.answered() }
        return (data, http)
    }

    private static func paceMessage(_ code: String) -> String {
        code == "MW430" ? "Your location jumped. Give it a moment and try again."
                        : "Slow down a little. Try again in a few minutes."
    }

    /// Turns the database's own words into somebody's.
    ///
    /// Postgres reports a handle collision as `duplicate key value violates
    /// unique constraint "profiles_handle_key"`, and that string was reaching
    /// people in a toast. A constraint name is a fact about our schema; it
    /// tells the person nothing they can act on, and it reads like the app
    /// broke rather than like a name being taken.
    private static func humanReadable(_ detail: String, code: String?) -> String {
        let lower = detail.lowercased()
        // 23505 is unique_violation.
        if code == "23505" || lower.contains("duplicate key value") {
            if lower.contains("handle") { return "That handle is already taken. Try another." }
            return "Something with those details already exists."
        }
        // 23514 is check_violation — a value outside what the column permits.
        if code == "23514" { return "Some of those details aren't allowed. Check and try again." }
        if code == "42501" || lower.contains("permission denied") {
            return "You don't have permission to do that."
        }
        // Meadow's own refusals (MW001 too far, MW004 weekly limit, MW429
        // slow down...) and the RPCs' plain refusals are written for people.
        if let code, code.hasPrefix("MW") || code == "P0002" || code == "22023" { return detail }
        // Anything else is the server's words, or a proxy's HTML error page.
        // Kept for debugging, never shown.
        print("[backend] unmapped error \(code ?? "-"): \(detail.prefix(300))")
        return "Something went wrong. Try again in a moment."
    }

    /// The typed spelling of `rpc(_:params:)`, for new calls: the body is
    /// `Encodable`, so nothing new goes through `JSONSerialization`.
    private func rpc<T: Decodable, Body: Encodable>(_ name: String, body: Body) async throws -> T {
        let data = try await request("rpc/\(name)", method: "POST", body: try JSONEncoder().encode(body))
        return try decoder.decode(T.self, from: data)
    }

    struct NoParams: Encodable {}

    private struct Position: Encodable {
        var lat: Double
        var lon: Double
    }

    private func rpc<T: Decodable>(_ name: String, params: [String: Any]) async throws -> T {
        let body = try JSONSerialization.data(withJSONObject: params)
        let data = try await request("rpc/\(name)", method: "POST", body: body)
        return try decoder.decode(T.self, from: data)
    }

    // MARK: - Row payloads

    /// Internal rather than private so `DeletedAuthorTests` can decode the
    /// server's anonymous-seed row exactly as the backend does.
    struct SeedRow: Codable {
        var id: UUID
        /// Null for an anonymous seed whose planter deleted their account.
        var user_id: UUID?
        /// Set only for those anonymous seeds; see `DeletedAuthor`.
        var deleted_author_tag: String?
        var provider: String?
        /// Null for a seed `nearby_seeds` is withholding; see `asSeed`.
        var provider_track_id: String?
        var track_name: String?
        var artist_name: String?
        var album_name: String?
        var album_art_url: String?
        var preview_url: String?
        var genre: String?
        var message: String?
        var lat: Double
        var lng: Double
        var created_at: Date
        var expires_at: Date
        var pick_ups: Int?
        var like_count: Int?
        var comment_count: Int?
        var collected_by_me: Bool?
        var liked_by_me: Bool?
        /// Only `nearby_seeds` returns this — the garden is a list, not
        /// markers — so it is optional rather than assumed.
        var planter_marker_skin: String?
        /// 029; absent from older servers, which only had circles.
        var planter_marker_shape: String?
        /// Also `nearby_seeds` only (021).
        var planter_is_curator: Bool?
        var planter_is_official: Bool?
        /// `nearby_seeds_v3` and `reveal_seed` (036): you revealed it once.
        /// False rows carry no song at all (every track column null).
        var is_revealed: Bool?

        func asSeed() -> Seed {
            // No track id means the server held the song back (not revealed).
            // The placeholder keeps the model whole and tells the client to
            // refetch once it is close enough.
            let track = provider_track_id.map { trackID in
                MusicTrack(
                    provider: MusicProviderKind(rawValue: provider ?? "") ?? .previewCatalog,
                    providerTrackID: trackID,
                    title: track_name ?? "",
                    artistName: artist_name ?? "",
                    albumName: album_name,
                    artworkURL: album_art_url.flatMap(URL.init(string:)),
                    previewURL: preview_url.flatMap(URL.init(string:)),
                    genre: genre,
                    durationMillis: nil,
                    externalURL: MusicTrack.storeURL(provider: provider, trackID: trackID))
            } ?? .withheld
            var seed = Seed(
                id: id,
                planterID: user_id,
                deletedAuthorTag: deleted_author_tag,
                track: track,
                message: message,
                latitude: lat,
                longitude: lng,
                createdAt: created_at,
                expiresAt: expires_at,
                pickUpCount: pick_ups ?? 0,
                likeCount: like_count ?? 0,
                commentCount: comment_count ?? 0)
            seed.isCollectedByMe = collected_by_me ?? false
            seed.isLikedByMe = liked_by_me ?? false
            seed.planterMarkerSkin = planter_marker_skin.map(MarkerSkin.init(rawValue:)) ?? .matte
            seed.planterMarkerShape = planter_marker_shape.flatMap(MarkerShape.init(rawValue:)) ?? .circle
            seed.planterIsCurator = planter_is_curator ?? false
            seed.planterIsOfficial = planter_is_official ?? false
            seed.isRevealedToMe = (is_revealed ?? false) && !track.isWithheld
            return seed
        }
    }

    /// Internal so `NameplateDecodingTests` can decode a row as the backend does.
    struct ProfileRow: Codable {
        var id: UUID
        var handle: String
        var display_name: String
        var bio: String?
        var avatar_url: String?
        var banner_url: String?
        var website: String?
        var location: String?
        var marker_skin: String?
        var marker_shape: String?
        var favorite_track: MusicTrack?
        var is_premium: Bool?
        var is_curator: Bool?
        var is_official: Bool?
        var created_at: Date
        var follower_count: Int?
        var following_count: Int?
        var seeds_planted: Int?
        var seeds_collected: Int?
        // 028. Absent on an older server, so optional like the rest.
        var quest_level: Int?
        var quest_badge_tier: String?
        /// Meadow+ (042): null when free or hidden; `quest_badge_tier`
        /// follows it, except on your own row.
        var badge_kind: String?
        /// Nameplates (1.0): null for none, absent on an older server.
        var nameplate_id: String?

        func asProfile() -> UserProfile {
            var profile = UserProfile(
                id: id,
                handle: handle,
                displayName: display_name,
                bio: bio ?? "",
                avatarURL: avatar_url.flatMap(URL.init(string:)),
                bannerURL: banner_url.flatMap(URL.init(string:)),
                website: ProfileLinks.openableWebsite(website.flatMap(URL.init(string:))),
                location: location.flatMap(ProfileLinks.location),
                favoriteTrack: favorite_track,
                markerSkin: marker_skin.map(MarkerSkin.init(rawValue:)) ?? .matte,
                markerShape: marker_shape.flatMap(MarkerShape.init(rawValue:)) ?? .circle,
                joinedAt: created_at,
                isPremium: is_premium ?? false,
                isCurator: is_curator ?? false,
                isOfficial: is_official ?? false,
                followerCount: follower_count ?? 0,
                followingCount: following_count ?? 0,
                seedsPlanted: seeds_planted ?? 0,
                seedsCollected: seeds_collected ?? 0)
            profile.questLevel = quest_level
            profile.questBadge = quest_badge_tier.flatMap(RankTier.init(rawValue:))
            profile.plusBadge = badge_kind.flatMap(PlusBadgeKind.init(rawValue:))
            profile.nameplateID = nameplate_id.flatMap { $0.isEmpty ? nil : $0 }
            return profile
        }
    }

    private struct CommentRow: Codable {
        var id: UUID
        /// Named for the activity, which for a planted seed *is* the seed.
        var activity_id: UUID
        var user_id: UUID
        var author_avatar_url: String?
        var author_handle: String?
        var author_display_name: String?
        var text: String
        var created_at: Date
        var author_is_curator: Bool?
        var author_is_official: Bool?
        var author_badge_kind: String?
        var author_badge_tier: String?
        var reply_to_comment_id: UUID?
        var reply_to_user_id: UUID?
        var reply_to_handle: String?
        /// Absent before 060.
        var like_count: Int?
        var liked_by_me: Bool?
        /// Absent before 061.
        var view_count: Int?

        func asComment() -> SeedComment {
            SeedComment(
                id: id, seedID: activity_id, authorID: user_id,
                // Only reachable now when the view itself has no author to
                // join — a deleted account. Every write path reads back
                // through the view, so this is no longer the shape a
                // freshly-posted comment arrives in.
                authorHandle: author_handle ?? "someone",
                authorDisplayName: author_display_name ?? "Someone",
                authorAvatarURL: author_avatar_url.flatMap(URL.init(string:)),
                text: text, createdAt: created_at,
                authorIsCurator: author_is_curator ?? false,
                authorIsOfficial: author_is_official ?? false,
                authorPlusBadge: author_badge_kind.flatMap(PlusBadgeKind.init(rawValue:)),
                authorBadgeTier: author_badge_tier.flatMap(RankTier.init(rawValue:)),
                replyToCommentID: reply_to_comment_id,
                replyToUserID: reply_to_user_id,
                replyToHandle: reply_to_handle,
                likeCount: like_count,
                isLikedByMe: liked_by_me ?? false,
                viewCount: view_count)
        }
    }

    // MARK: - MeadowBackend

    /// Nothing to do: the auth service makes the profile row when the account
    /// is created (`auth.js`, `on conflict (id) do nothing`), and it is the
    /// only writer. This used to insert one too, on every launch, which the
    /// server refused as a duplicate key when signed in and by RLS when
    /// signed out (17 and 26 refusals in the audit of 2026-10-15).
    func bootstrap(around coordinate: CLLocationCoordinate2D?, places: [Place]) async {}

    /// The pre-036 read, for a server without `nearby_seeds_v3`: the caller
    /// comes from the JWT, songs are withheld beyond 80 m and the radius is
    /// capped at 150 m (007_seed_distance.sql). `nearby_seeds_v2` itself is
    /// closed to clients (009, 014).
    func legacyNearbySeeds(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Seed] {
        let rows: [SeedRow] = try await rpc("nearby_seeds", params: [
            "lat": coordinate.latitude,
            "lon": coordinate.longitude,
            "radius": min(radius, 150),
        ])
        return rows.map { $0.asSeed() }
    }

    func gardenSeeds() async throws -> (planted: [Seed], collected: [Seed]) {
        let plantedRows: [SeedRow] = try await rpc("garden_planted", params: ["in_user_id": currentUserID.uuidString])
        let collectedRows: [SeedRow] = try await rpc("garden_collected", params: ["in_user_id": currentUserID.uuidString])
        return (plantedRows.map { $0.asSeed() }, collectedRows.map { $0.asSeed() })
    }

    /// Goes through `plant_seed` (009_lockdown.sql), which enforces the weekly
    /// limit and sets the seed's creation time and lifetime itself; the
    /// `lifetime` argument is only the mock backend's. Out of seeds arrives as
    /// MW004, with the server's own message.
    func plantSeed(track: MusicTrack, message: String?, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed {
        try await plant("plant_seed", track: track, message: message, at: location)
    }

    /// A server without 042 has no `auto_plant_seed`: plant the old way.
    func autoPlantSeed(track: MusicTrack, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed {
        do {
            return try await plant(MeadowPlusContract.autoPlant, track: track, message: nil, at: location)
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            return try await plant("plant_seed", track: track, message: nil, at: location)
        }
    }

    private func plant(_ function: String, track: MusicTrack, message: String?, at location: WriteLocation) async throws -> Seed {
        try ObjectionableText.check(message)
        let params: [String: Any] = [
            "provider": track.provider.rawValue,
            "provider_track_id": track.providerTrackID,
            "track_name": track.title,
            "artist_name": track.artistName,
            "lat": location.latitude,
            "lon": location.longitude,
            "album_name": track.albumName as Any,
            "album_art_url": track.artworkURL?.absoluteString as Any,
            "preview_url": track.previewURL?.absoluteString as Any,
            "genre": track.genre as Any,
            "message": message as Any,
            // A text[] with a GIN index server-side, so a feed scoped to any
            // level in the chain stays one indexed lookup.
            "place_ids": location.placeIDs,
            "place_name": location.placeName as Any,
        ]
        let row: SeedRow = try await rpc(function, params: params)
        return row.asSeed()
    }

    /// Goes through `collect_seed` (005_seed_distance.sql) rather than a plain
    /// insert into `collections`, so the 50 m and expiry rules are the
    /// server's to enforce. Its refusals arrive as SQLSTATEs and map back onto
    /// the verdicts the app already has copy for.
    func collect(seedID: UUID, at coordinate: CLLocationCoordinate2D) async throws -> CollectResult {
        do {
            let outcome: String = try await rpc("collect_seed", params: [
                "seed_id": seedID.uuidString,
                "lat": coordinate.latitude,
                "lon": coordinate.longitude,
            ])
            return outcome == "already_collected" ? .alreadyCollected : .collected
        } catch BackendError.constraint(let code, _) {
            switch code {
            case "MW001": return .tooFar
            case "MW002": return .expired
            case "MW003": return .ownSeed
            case "23505": return .alreadyCollected // unique(user_id, seed_id)
            case "P0002": throw BackendError.notFound
            // The server's own words say to wait, which is the useful part.
            case "MW429", "MW430": throw BackendError.constraint(code: code, message: Self.paceMessage(code))
            default:      throw BackendError.constraint(code: code, message: "Couldn't collect that seed.")
            }
        }
    }

    // MARK: - Notifications

    /// Reads the `notifications` view.
    ///
    /// The view, the `notification_events` table behind it and the triggers
    /// that fill it are in `docs/sql/001_notifications.sql`. Two things about
    /// that design matter from here:
    ///
    /// - The collapse happens in the database, because a row has to be able to
    ///   count past whatever page the app is holding.
    /// - Events are born in triggers, never written by this client. Writing
    ///   the like *and* the notification from here is two writes with no
    ///   transaction between them, which is how an inbox ends up disagreeing
    ///   with the thing it is about.
    func notifications(after cursor: String?, limit: Int) async throws -> NotificationPage {
        var query = [
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "order", value: "last_event_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor { query.append(URLQueryItem(name: "last_event_at", value: "lt.\(cursor)")) }

        let data = try await inbox(query)
        let rows = try decoder.decode([NotificationRow].self, from: data)
        let items = rows.compactMap { $0.asNotification() }

        let next = items.count == limit
            ? items.last.map { Self.cursorString($0.lastEventAt) }
            : nil
        return NotificationPage(items: items,
                                nextCursor: next,
                                unreadCount: try await unreadNotificationCount())
    }

    /// 058's inbox, which has replies; the older view, which 1.0 and 1.1
    /// read and which leaves them out, on a server before 058.
    private func inbox(_ query: [URLQueryItem]) async throws -> Data {
        do {
            return try await request("notifications_v2", query: query)
        } catch BackendError.constraint(let code, _) where Self.missingRelationCodes.contains(code) {
            return try await request("notifications", query: query)
        }
    }

    func unreadNotificationCount() async throws -> Int {
        let data = try await inbox([
            URLQueryItem(name: "select", value: "kind"),
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "is_read", value: "is.false"),
        ])
        return (try decoder.decode([[String: String]].self, from: data)).count
    }

    func markNotificationsRead(_ notifications: [MeadowNotification]) async throws {
        guard !notifications.isEmpty else { return }
        // Three columns per row, matched as columns. Neither RPC takes a user
        // id: the server reads the caller from the JWT, because a user id in
        // the payload is a user id the client can change — and marking
        // somebody else's inbox read is a small but real thing to be able to do.
        let rows: [[String: Any]] = notifications.map {
            [
                "kind": $0.kind.key,
                "subject_kind": $0.subject.wireKind,
                "subject_id": $0.subject.wireID?.uuidString ?? NSNull(),
            ]
        }
        let body = try JSONSerialization.data(withJSONObject: ["in_rows": rows])
        _ = try await request("rpc/mark_notifications_read", method: "POST", body: body)
    }

    func markAllNotificationsRead() async throws {
        let body = try JSONSerialization.data(withJSONObject: [String: Any]())
        _ = try await request("rpc/mark_all_notifications_read", method: "POST", body: body)
    }

    func registerDeviceToken(_ token: String, environment: RemotePush.Environment) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["token": token, "env": environment.rawValue])
        _ = try await request("rpc/register_device_token", method: "POST", body: body)
    }

    func unregisterDeviceToken(_ token: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["token": token])
        _ = try await request("rpc/unregister_device_token", method: "POST", body: body)
    }

    /// Both reads go through views the feed already uses (`activity_feed`,
    /// `activity_comments_with_authors`), so this needs no migration: the
    /// notification view's `subject_title` stays the fallback.
    func activities(ids: [UUID]) async throws -> [Activity] {
        guard !ids.isEmpty else { return [] }
        let list = Set(ids).map(\.uuidString).joined(separator: ",")
        return try await page([URLQueryItem(name: "id", value: "in.(\(list))")], limit: .max).items
    }

    func recentComments(on activityIDs: [UUID], limit: Int) async throws -> [SeedComment] {
        guard !activityIDs.isEmpty else { return [] }
        let list = Set(activityIDs).map(\.uuidString).joined(separator: ",")
        let data = try await request("activity_comments_with_authors", query: [
            URLQueryItem(name: "activity_id", value: "in.(\(list))"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ])
        return try decoder.decode([CommentRow].self, from: data).map { $0.asComment() }
    }

    func seed(_ id: UUID) async throws -> Seed {
        let data = try await request("seed_cards", query: [
            URLQueryItem(name: "id", value: "eq.\(id.uuidString)"),
            URLQueryItem(name: "limit", value: "1"),
        ])
        guard let row = try decoder.decode([SeedRow].self, from: data).first else {
            throw BackendError.notFound
        }
        return row.asSeed()
    }

    /// The server's count since Monday 00:00 UTC and this account's limit,
    /// the same rules `plant_seed` enforces, so the two can never disagree
    /// about "this week" or about how many (021).
    func plantingAllowance() async throws -> PlantingAllowance {
        let rows: [PlantingAllowance] = try await rpc("planting_allowance", body: NoParams())
        return rows.first ?? .standard
    }

    /// Rounded and coarse on the server (`nearest_seed`, 021). An empty
    /// answer means no uncollected seed anywhere (035).
    func nearestSeed(to coordinate: CLLocationCoordinate2D) async throws -> NearestSeed? {
        let rows: [NearestSeed] = try await rpc("nearest_seed",
                                                body: Position(lat: coordinate.latitude, lon: coordinate.longitude))
        return rows.first
    }

    private struct AreaQuery: Encodable {
        var lat: Double
        var lon: Double
        var radius_m: Int
    }

    func seedAreas(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [SeedArea] {
        do {
            let rows: [SeedAreaRow] = try await rpc("seed_areas", body: AreaQuery(lat: coordinate.latitude,
                                                                                 lon: coordinate.longitude,
                                                                                 radius_m: Int(radius)))
            return rows.compactMap(\.area)
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported("seed_areas")
        }
    }

    /// The map and the seed sheet still speak in seed ids. A planted seed's
    /// activity id is that same id, so this is the same row — not a parallel
    /// one that would let the two counts drift apart.
    func setLiked(_ liked: Bool, seedID: UUID) async throws {
        try await setLiked(liked, activityID: seedID)
    }

    func comments(for seedID: UUID) async throws -> [SeedComment] {
        let data = try await request("activity_comments_with_authors", query: [
            URLQueryItem(name: "activity_id", value: "eq.\(seedID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.asc"),
        ])
        return try decoder.decode([CommentRow].self, from: data).map { $0.asComment() }
    }

    func addComment(_ text: String, to seedID: UUID, replyingTo reply: CommentReply?) async throws -> SeedComment {
        try ObjectionableText.check(text)
        var fields: [String: String] = [
            "user_id": currentUserID.uuidString,
            "activity_id": seedID.uuidString,
            "text": text,
        ]
        // The server decides who is answered from these (058); a client
        // cannot aim a reply at anyone else.
        switch reply {
        case .note(let planter): fields["reply_to_user_id"] = planter.uuidString
        case .comment(let parent): fields["reply_to_comment_id"] = parent.id.uuidString
        case nil: break
        }
        // `select=id`: the new row's id is all this reads back, and all the
        // column grant on the base table allows (009_lockdown.sql).
        let data: Data
        do {
            data = try await request("activity_comments", method: "POST",
                                     query: [URLQueryItem(name: "select", value: "id")],
                                     body: try JSONSerialization.data(withJSONObject: fields))
        } catch BackendError.constraint(let code, _) where reply != nil && Self.missingColumnCodes.contains(code) {
            // A server before 058 has no reply columns: post it as a plain
            // comment rather than losing it.
            return try await addComment(text, to: seedID, replyingTo: nil)
        }

        // Only the id — the same trap `post` fell into. An insert returns the
        // *base table*, and the author's handle, name and avatar are not
        // columns on it: they come from the join in
        // `activity_comments_with_authors`, which an INSERT never goes
        // through. `CommentRow` holds them as optionals, so unlike `post` this
        // did not throw — it decoded happily and fell through to the "Someone
        // / @someone" fallback, so a comment appeared unattributed until the
        // thread was refetched.
        struct InsertedID: Decodable { var id: UUID }
        guard let inserted = try decoder.decode([InsertedID].self, from: data).first else {
            throw BackendError.network("Insert returned no row.")
        }

        // Read it back through the view, so a comment reads identically the
        // moment it is posted and after a refresh.
        let view = try await request("activity_comments_with_authors", query: [
            URLQueryItem(name: "id", value: "eq.\(inserted.id.uuidString)"),
        ])
        guard let row = try decoder.decode([CommentRow].self, from: view).first else {
            throw BackendError.network("Comment was posted but could not be read back.")
        }
        return row.asComment()
    }

    // MARK: Repeat song comments (024)

    /// A repeat-song thread's row. It carries the owner rather than an
    /// activity; the comment's `seedID` holds the owner's id, which nothing in
    /// a comment row reads.
    private struct RepeatCommentRow: Decodable {
        var id: UUID
        var owner_id: UUID
        var user_id: UUID
        var author_avatar_url: String?
        var author_handle: String?
        var author_display_name: String?
        var text: String
        var created_at: Date
        var author_is_curator: Bool?
        var author_is_official: Bool?
        var author_badge_kind: String?
        var author_badge_tier: String?

        func asComment() -> SeedComment {
            SeedComment(
                id: id, seedID: owner_id, authorID: user_id,
                authorHandle: author_handle ?? "someone",
                authorDisplayName: author_display_name ?? "Someone",
                authorAvatarURL: author_avatar_url.flatMap(URL.init(string:)),
                text: text, createdAt: created_at,
                authorIsCurator: author_is_curator ?? false,
                authorIsOfficial: author_is_official ?? false,
                authorPlusBadge: author_badge_kind.flatMap(PlusBadgeKind.init(rawValue:)),
                authorBadgeTier: author_badge_tier.flatMap(RankTier.init(rawValue:)))
        }
    }

    /// What PostgREST answers for a table or view it has never heard of: the
    /// schema-cache miss (PGRST205, PGRST200 on older versions) and Postgres's
    /// own undefined table. Each means 024 has not been applied yet.
    private static let missingRelationCodes: Set<String> = ["PGRST205", "PGRST200", "42P01"]

    /// Runs a repeat-song request, turning "no such table" into `unsupported`
    /// so the app can ship before the migration does.
    private func repeatThread<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch BackendError.constraint(let code, _) where Self.missingRelationCodes.contains(code) {
            throw MeadowBackendError.unsupported("Comments on repeat songs aren't available yet.")
        }
    }

    func comments(on repeatSong: RepeatSong) async throws -> [SeedComment] {
        try await repeatThread {
            let data = try await request("repeat_song_comments_with_authors", query: [
                URLQueryItem(name: "owner_id", value: "eq.\(repeatSong.owner.id.uuidString)"),
                URLQueryItem(name: "track_id", value: "eq.\(repeatSong.track.id)"),
                URLQueryItem(name: "order", value: "created_at.asc"),
            ])
            return try decoder.decode([RepeatCommentRow].self, from: data).map { $0.asComment() }
        }
    }

    func addComment(_ text: String, on repeatSong: RepeatSong) async throws -> SeedComment {
        try ObjectionableText.check(text)
        return try await repeatThread {
            let body = try JSONSerialization.data(withJSONObject: [
                "owner_id": repeatSong.owner.id.uuidString,
                "track_id": repeatSong.track.id,
                "user_id": currentUserID.uuidString,
                "text": text,
            ])
            // Only the id, then read back through the view, as
            // `addComment(_:to:)` does and for the same reason: the author's
            // name is a join an insert never goes through.
            let data = try await request("repeat_song_comments", method: "POST",
                                         query: [URLQueryItem(name: "select", value: "id")], body: body)
            struct InsertedID: Decodable { var id: UUID }
            guard let inserted = try decoder.decode([InsertedID].self, from: data).first else {
                throw BackendError.network("Insert returned no row.")
            }
            let view = try await request("repeat_song_comments_with_authors", query: [
                URLQueryItem(name: "id", value: "eq.\(inserted.id.uuidString)"),
            ])
            guard let row = try decoder.decode([RepeatCommentRow].self, from: view).first else {
                throw BackendError.network("Comment was posted but could not be read back.")
            }
            return row.asComment()
        }
    }

    func likesGivenThisWeek() async throws -> Int {
        let iso = ISO8601DateFormatter().string(from: QuestFactory.currentWeekStart)
        let data = try await request("activity_likes", query: [
            URLQueryItem(name: "select", value: "activity_id"),
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "created_at", value: "gte.\(iso)"),
        ])
        return (try decoder.decode([[String: UUID]].self, from: data)).count
    }

    // MARK: - Feed

    /// One row of `activity_feed` — the view that joins the author in and
    /// resolves the viewer's own flags from the JWT, so a page is one round
    /// trip rather than N+1.
    ///
    /// Note there is no `lat`/`lng` here, and that is deliberate on the server
    /// side too: the feed names a room, never a point.
    private struct ActivityRow: Decodable {
        var id: UUID
        var kind: String
        var body: String?
        var media: [MediaRow]?
        var seed_id: UUID?
        var place_name: String?
        var created_at: Date
        var like_count: Int
        var repost_count: Int
        var comment_count: Int
        var actor_id: UUID
        var actor_handle: String
        var actor_display_name: String
        var actor_avatar_url: String?
        var actor_is_premium: Bool?
        var is_liked_by_me: Bool?
        var is_reposted_by_me: Bool?
        var actor_is_curator: Bool?
        var actor_is_official: Bool?
        var is_pinned: Bool?
        var actor_badge_tier: String?
        /// The actor's Meadow+ badge (042); null when free or hidden.
        var badge_kind: String?

        struct MediaRow: Decodable {
            var id: UUID
            var kind: String
            var url: String
            var aspect_ratio: Double?
            var video_url: String?
        }

        /// `seed` is resolved separately and passed in — PostgREST can embed it,
        /// but the embed shape changes with the FK name and this stays legible.
        func asActivity(seed: Seed?) -> Activity {
            let attachments = (media ?? []).compactMap { item -> PostMedia? in
                guard let url = URL(string: item.url) else { return nil }
                return PostMedia(id: item.id,
                                 kind: PostMedia.Kind(rawValue: item.kind) ?? .photo,
                                 url: url,
                                 aspectRatio: item.aspect_ratio ?? 1,
                                 videoURL: item.video_url.flatMap(URL.init(string:)))
            }

            let payload: Activity.Payload
            switch kind {
            case "planted":   payload = seed.map { .planted($0) } ?? .text(body: body ?? "", media: attachments, seed: nil)
            case "collected": payload = seed.map { .collected($0) } ?? .text(body: body ?? "", media: attachments, seed: nil)
            default:          payload = .text(body: body ?? "", media: attachments, seed: seed)
            }

            return Activity(
                id: id,
                actor: ActivityActor(id: actor_id,
                                     displayName: actor_display_name,
                                     handle: actor_handle,
                                     avatarURL: actor_avatar_url.flatMap(URL.init(string:)),
                                     isPremium: actor_is_premium ?? false,
                                     isCurator: actor_is_curator ?? false,
                                     isOfficial: actor_is_official ?? false,
                                     badgeTier: actor_badge_tier.flatMap(RankTier.init(rawValue:)),
                                     plusBadge: badge_kind.flatMap(PlusBadgeKind.init(rawValue:))),
                createdAt: created_at,
                payload: payload,
                counts: .init(likes: like_count, comments: comment_count, reposts: repost_count),
                placeName: place_name,
                isLikedByMe: is_liked_by_me ?? false,
                isRepostedByMe: is_reposted_by_me ?? false,
                isPinned: is_pinned ?? false)
        }
    }

    /// Fetches the seeds a page of activity refers to, in one request, and
    /// hands back a lookup. Without this every row carrying a seed would be its
    /// own round trip.
    private func seeds(for rows: [ActivityRow]) async throws -> [UUID: Seed] {
        try await seedCards(ids: Set(rows.compactMap(\.seed_id)))
    }

    /// `seed_cards` for these ids, in one request. Ids the reader may not see
    /// are simply absent.
    private func seedCards(ids: Set<UUID>) async throws -> [UUID: Seed] {
        guard !ids.isEmpty else { return [:] }
        let list = ids.map(\.uuidString).joined(separator: ",")
        let data = try await request("seed_cards", query: [
            URLQueryItem(name: "id", value: "in.(\(list))"),
        ])
        let seeds = try decoder.decode([SeedRow].self, from: data).map { $0.asSeed() }
        return Dictionary(seeds.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func page(_ query: [URLQueryItem], limit: Int) async throws -> ActivityPage {
        let data = try await request("activity_feed", query: query)
        let rows = try decoder.decode([ActivityRow].self, from: data)
        let seeds = try await seeds(for: rows)
        let items = rows.map { $0.asActivity(seed: $0.seed_id.flatMap { seeds[$0] }) }

        // A full page means there is probably another; the cursor is the last
        // row's timestamp, which is exactly what `created_at=lt.` consumes.
        let next = items.count == limit
            ? items.last.map { Self.cursorString($0.createdAt) }
            : nil
        return ActivityPage(items: items, nextCursor: next)
    }

    private struct PostsFeedParams: Encodable {
        var in_before: String?
        var in_limit: Int
        var in_place_id: String?
        var in_following: Bool
    }

    /// The Feed tab: posts only (055, `activity_feed_posts`). On a server
    /// without 055 the old view is asked for posts only instead, which keeps
    /// pages full; anything that is not a post is dropped on arrival either way.
    func postsFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage {
        let params = PostsFeedParams(
            in_before: cursor, in_limit: limit,
            in_place_id: scope == .place ? place?.id : nil,
            in_following: scope == .following)
        let data: Data
        do {
            data = try await request("rpc/activity_feed_posts", method: "POST",
                                     body: try JSONEncoder().encode(params))
        } catch BackendError.constraint(let code, _) where code == "PGRST202" {
            let page = try await activityFeed(scope: scope, place: place, after: cursor, limit: limit,
                                              postsOnly: true)
            return ActivityPage(items: page.items.filter(\.isFeedPost), nextCursor: page.nextCursor)
        }
        let rows = try decoder.decode([ActivityRow].self, from: data)
        let seeds = try await seeds(for: rows)
        let items = rows.map { $0.asActivity(seed: $0.seed_id.flatMap { seeds[$0] }) }
        let next = items.count == limit ? items.last.map { Self.cursorString($0.createdAt) } : nil
        return ActivityPage(items: items.filter(\.isFeedPost), nextCursor: next)
    }

    func activityFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage {
        try await activityFeed(scope: scope, place: place, after: cursor, limit: limit, postsOnly: false)
    }

    private func activityFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int,
                              postsOnly: Bool) async throws -> ActivityPage {
        var query = [
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor { query.append(URLQueryItem(name: "created_at", value: "lt.\(cursor)")) }
        if postsOnly { query.append(URLQueryItem(name: "kind", value: "eq.post")) }

        switch scope {
        case .following:
            // Yours as well as theirs — a feed that hides your own posts reads
            // as though they failed to send.
            query.append(URLQueryItem(
                name: "or",
                value: "(actor_followed_by_me.is.true,actor_id.eq.\(currentUserID.uuidString))"))
        case .place:
            // A containment test against the GIN index on `place_ids`, so
            // scoping to a city costs the same as scoping to a street. Nil is
            // the honest "Everyone": no filter at all.
            if let place {
                query.append(URLQueryItem(name: "place_ids", value: "cs.{\(place.id)}"))
            }
        }
        return try await page(query, limit: limit)
    }

    @discardableResult
    func post(_ body: String, media: [PostMedia], seedID: UUID?, at location: WriteLocation?) async throws -> Activity {
        try ObjectionableText.check(body)
        var payload: [String: Any] = [
            "actor_id": currentUserID.uuidString,
            "kind": "post",
            "body": body,
            "media": media.map {
                [
                    "id": $0.id.uuidString, "kind": $0.kind.rawValue,
                    "url": $0.url.absoluteString, "aspect_ratio": $0.aspectRatio,
                    "video_url": $0.videoURL?.absoluteString as Any,
                ]
            },
        ]
        if let seedID { payload["seed_id"] = seedID.uuidString }
        if let location {
            payload["location"] = "POINT(\(location.longitude) \(location.latitude))"
            payload["place_ids"] = location.placeIDs
            payload["place_name"] = location.placeName as Any
        }

        let data = try await request("activity", method: "POST",
                                     query: [URLQueryItem(name: "select", value: "id")],
                                     body: try JSONSerialization.data(withJSONObject: payload))

        // Only the id. The insert returns the *base table*, which has no author
        // columns at all — decoding it as an `ActivityRow` threw "the data
        // couldn't be read because it is missing" *after* the row had already
        // been written, so posting reported failure on a post that had worked.
        struct InsertedID: Decodable { var id: UUID }
        guard let inserted = try decoder.decode([InsertedID].self, from: data).first else {
            throw BackendError.network("Insert returned no row.")
        }

        // Now read it back through the view, which does have the author.
        let view = try await request("activity_feed", query: [
            URLQueryItem(name: "id", value: "eq.\(inserted.id.uuidString)"),
        ])
        guard let row = try decoder.decode([ActivityRow].self, from: view).first else {
            throw BackendError.network("Post was written but could not be read back.")
        }
        let seed = try await seeds(for: [row])
        return row.asActivity(seed: row.seed_id.flatMap { seed[$0] })
    }

    func activity(by userID: UUID, lane: ActivityLane, limit: Int, before: Date?) async throws -> [Activity] {
        var query = [
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor = Self.cursor(before) { query.append(cursor) }
        switch lane {
        case .posts:
            return try await wall(of: userID, limit: limit, before: before)
        case .replies:
            return try await replies(by: userID, limit: limit, before: before)
        case .reposts:
            // Every row here is a repost, so the attribution line the wall
            // needs would just repeat the tab's own name on each one. The
            // repost time is kept, because that is the order they belong in.
            return try await passedOn(by: userID, limit: limit, before: before).map {
                var item = $0
                item.repostedBy = nil
                return item
            }
        case .likes:
            // Yours alone, and not because the rows are unreadable: the lane
            // is not offered on anybody else's profile at all.
            guard userID == currentUserID else { return [] }
            query.append(URLQueryItem(name: "is_liked_by_me", value: "is.true"))
        }
        return try await page(query, limit: limit).items
    }

    private struct RepostRow: Decodable {
        var activity_id: UUID
        var created_at: Date
    }

    /// Somebody's wall: what they wrote, and what they passed on, interleaved
    /// by when each of those happened.
    ///
    /// Two requests rather than one, because the feed view has no reposter
    /// column — it can only answer "did *I* repost this", which is useless for
    /// describing somebody else's wall and, worse, is true wherever you meet
    /// the post rather than only where the repost is the reason it is there.
    /// The repost table is world-readable, so the join happens here instead.
    ///
    /// A repost is its own entry, not a filter over the original. That is what
    /// lets you repost your own old post and have it surface again while the
    /// original stays where it was written.
    ///
    /// Paged as a merge: `limit` of each, both older than the cursor, then the
    /// newest `limit` of the two. Whatever is cut comes back on the next page,
    /// because the cursor is the last entry that was kept.
    private func wall(of userID: UUID, limit: Int, before: Date?) async throws -> [Activity] {
        var query = [
            URLQueryItem(name: "actor_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor = Self.cursor(before) { query.append(cursor) }
        let authored = try await page(query, limit: limit).items

        let passedOn = try await passedOn(by: userID, limit: limit, before: before, hints: authored)
        let merged = (authored + passedOn)
            .sorted { ($0.repostedAt ?? $0.createdAt) > ($1.repostedAt ?? $1.createdAt) }

        // The pinned post heads the first page only. Read through the feed
        // view, so a blocked author's pin or one the viewer reported stays
        // hidden like the rest of their posts.
        guard before == nil else { return Array(merged.prefix(limit)) }
        let pinned = try await page([
            URLQueryItem(name: "actor_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "is_pinned", value: "is.true"),
            URLQueryItem(name: "limit", value: "1")
        ], limit: 1).items.first
        return PostTimeline.wallPage(pinned: pinned, merged: merged, limit: limit)
    }

    /// What somebody said under other people's posts and seeds.
    ///
    /// One query covers both, because a planted seed's activity id *is* its
    /// seed id — so a comment on a seed and a comment on a post are the same
    /// row, and this lane never has to know which it is looking at.
    ///
    /// The parent comes back with it. A comment on its own is unreadable:
    /// "lol" under nothing tells you neither who was being answered nor what
    /// about, which is the whole reason the lane needs two requests.
    private func replies(by userID: UUID, limit: Int, before: Date?) async throws -> [Activity] {
        // The authors view rather than the bare table, so the row already
        // carries the handle and avatar and no profile lookup is needed.
        var query = [
            URLQueryItem(name: "user_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor = Self.cursor(before) { query.append(cursor) }
        let data = try await request("activity_comments_with_authors", query: query)
        let comments = (try? decoder.decode([CommentRow].self, from: data)) ?? []
        guard !comments.isEmpty else { return [] }

        let ids = Set(comments.map(\.activity_id)).map(\.uuidString).joined(separator: ",")
        let parents = try await page([
            URLQueryItem(name: "id", value: "in.(\(ids))"),
            URLQueryItem(name: "limit", value: "\(comments.count)"),
        ], limit: comments.count).items
        let byID = Dictionary(parents.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        return comments.compactMap { row in
            guard let parent = byID[row.activity_id] else { return nil }
            let author = ActivityActor(
                id: row.user_id,
                displayName: row.author_display_name ?? row.author_handle ?? "Someone",
                handle: row.author_handle ?? "someone",
                avatarURL: row.author_avatar_url.flatMap(URL.init(string:)))
            // The comment's own id, so two replies to the same post are two
            // rows, and the row's date is when it was said rather than when
            // the thing it answers was posted.
            return Activity(id: row.id,
                            actor: author,
                            createdAt: row.created_at,
                            payload: .reply(text: row.text, parent: parent),
                            counts: .init(),
                            placeName: parent.placeName)
        }
    }

    /// What somebody passed on, newest repost first, attributed to them.
    ///
    /// Works for anybody, which the viewer flags on the feed view cannot do:
    /// `is_reposted_by_me` only ever describes you. The join table carries the
    /// reposter's id and is world-readable, so this is the honest source for
    /// "what did *they* repost".
    private func passedOn(by userID: UUID, limit: Int, before: Date? = nil,
                          hints: [Activity] = []) async throws -> [Activity] {
        var query = [
            URLQueryItem(name: "select", value: "activity_id,created_at"),
            URLQueryItem(name: "user_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        // The repost's own time, not the post's: that is the order this lane
        // and the wall sort by.
        if let cursor = Self.cursor(before) { query.append(cursor) }
        let repostData = try await request("activity_reposts", query: query)
        let reposts = (try? decoder.decode([RepostRow].self, from: repostData)) ?? []
        guard !reposts.isEmpty else { return [] }

        let ids = reposts.map(\.activity_id.uuidString).joined(separator: ",")
        let sources = try await page([
            URLQueryItem(name: "id", value: "in.(\(ids))"),
            URLQueryItem(name: "limit", value: "\(reposts.count)"),
        ], limit: reposts.count).items
        let byID = Dictionary(sources.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        // Usually free: a wall almost always contains something its owner
        // wrote, so the hints resolve the reposter without a profile request.
        guard let reposter = await wallActor(for: userID, hintedBy: hints + sources) else { return [] }

        return reposts.compactMap { row in
            guard var item = byID[row.activity_id] else { return nil }
            item.repostedBy = reposter
            item.repostedAt = row.created_at
            return item
        }
    }

    func searchActivity(_ query: String, author: UUID?, limit: Int) async throws -> [Activity] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        // `ilike` across the columns the view exposes. A `tsvector` column with
        // a GIN index replaces this once the corpus is big enough to need it.
        let escaped = needle.replacingOccurrences(of: ",", with: " ")
        var query = [
            URLQueryItem(name: "or", value: "(body.ilike.*\(escaped)*,actor_display_name.ilike.*\(escaped)*,actor_handle.ilike.*\(escaped)*)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let author { query.append(URLQueryItem(name: "actor_id", value: "eq.\(author.uuidString)")) }
        return try await page(query, limit: limit).items
    }

    func searchPeople(_ query: String, limit: Int) async throws -> [ActivityActor] {
        guard let term = PeopleSearchQuery.term(query) else { return [] }
        struct Row: Decodable {
            var id: UUID
            var handle: String
            var display_name: String
            var avatar_url: String?
            var is_premium: Bool?
            var is_curator: Bool?
            var is_official: Bool?
        }
        // The RPC (046) hides anybody blocked or muted in either direction,
        // which reading `profiles` could not: RLS only shows the viewer
        // their own blocks. It caps at 50 rows.
        let rows: [Row] = try await rpc("search_profiles", params: [
            "term": term,
            "max_rows": min(limit, 50),
        ])
        let actors = rows.map {
            ActivityActor(id: $0.id, displayName: $0.display_name, handle: $0.handle,
                          avatarURL: $0.avatar_url.flatMap(URL.init(string:)),
                          isPremium: $0.is_premium ?? false,
                          isCurator: $0.is_curator ?? false,
                          isOfficial: $0.is_official ?? false)
        }
        return PeopleSearchQuery.ranked(actors, for: term)
    }

    /// The people the viewer has blocked, dropped from follow lists here too
    /// so they go even against a server without 046.
    private func blockedIDs() async -> Set<UUID> {
        guard let data = try? await request("user_blocks", query: [
            URLQueryItem(name: "select", value: "blocked_id"),
            URLQueryItem(name: "blocker_id", value: "eq.\(currentUserID.uuidString)"),
        ]) else { return [] }
        let rows = (try? decoder.decode([[String: UUID]].self, from: data)) ?? []
        return Set(rows.compactMap { $0["blocked_id"] })
    }

    func postCount(of userID: UUID) async throws -> Int {
        // An exact count with no rows: PostgREST answers in `Content-Range`,
        // as "0-0/123", or "*/0" when there are none.
        let (_, response) = try await send("activity_feed", query: [
            URLQueryItem(name: "actor_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "select", value: "id"),
            URLQueryItem(name: "limit", value: "1"),
        ], headers: ["Prefer": "count=exact"])
        guard let range = response.value(forHTTPHeaderField: "Content-Range"),
              let total = range.split(separator: "/").last.flatMap({ Int($0) })
        else { throw BackendError.network("The server did not say how many posts there are.") }
        return total
    }

    func setReposted(_ reposted: Bool, activityID: UUID) async throws {
        try await setReaction("activity_reposts", on: activityID, present: reposted)
    }

    /// RLS limits the delete to your own rows, so somebody else's post comes
    /// back as an empty list rather than an error. The app only offers this
    /// on your own posts, and an already-deleted post is the same answer.
    func deletePost(_ activityID: UUID) async throws {
        _ = try await request("activity", method: "DELETE", query: [
            URLQueryItem(name: "id", value: "eq.\(activityID.uuidString)"),
            URLQueryItem(name: "select", value: "id")
        ])
    }

    func unplantSeed(id: UUID) async throws {
        let _: UUID = try await rpc("unplant_seed", body: ["seed_id": id])
    }

    func setPinnedPost(_ activityID: UUID?) async throws {
        // A dictionary rather than a struct, so an unpin sends
        // `"target": null`: a struct's synthesised encoding drops a nil key,
        // and PostgREST then finds no function with that signature.
        let body: [String: UUID?] = ["target": activityID]
        let _: UUID? = try await rpc("set_pinned_post", body: body)
    }

    /// Likes are keyed on the activity — and a planted seed's activity id is
    /// its seed id, so liking from the map and liking from the feed write the
    /// same row rather than two that drift apart.
    func setLiked(_ liked: Bool, activityID: UUID) async throws {
        try await setReaction("activity_likes", on: activityID, present: liked)
    }

    func reactors(of postID: UUID, kind: PostReaction, before: Date?, limit: Int) async throws -> [PostReactor] {
        struct Row: Decodable {
            var id: UUID
            var handle: String
            var display_name: String
            var avatar_url: String?
            var is_premium: Bool?
            var is_curator: Bool?
            var is_official: Bool?
            var reacted_at: Date
        }
        var params: [String: Any] = [
            "p_post": postID.uuidString, "p_kind": kind.rawValue, "p_limit": min(limit, 50),
        ]
        if let before { params["p_before"] = Self.cursorString(before) }
        let rows: [Row] = try await rpc("post_reactors", params: params)
        return rows.map {
            PostReactor(actor: ActivityActor(id: $0.id, displayName: $0.display_name, handle: $0.handle,
                                             avatarURL: $0.avatar_url.flatMap(URL.init(string:)),
                                             isPremium: $0.is_premium ?? false,
                                             isCurator: $0.is_curator ?? false,
                                             isOfficial: $0.is_official ?? false),
                        at: $0.reacted_at)
        }
    }

    private struct QuoteRow: Decodable {
        var activity_id: UUID
        var quoted_activity_id: UUID?
    }

    func setQuote(postID: UUID, quotedID: UUID) async throws {
        let body = try JSONSerialization.data(withJSONObject: [
            "p_post": postID.uuidString, "p_quoted": quotedID.uuidString,
        ])
        _ = try await request("rpc/set_post_quote", method: "POST", body: body)
    }

    func quotes(for postIDs: [UUID]) async throws -> [UUID: QuotedPost] {
        guard !postIDs.isEmpty else { return [:] }
        func list(_ ids: some Sequence<UUID>) -> String {
            "in.(\(ids.map(\.uuidString).joined(separator: ",")))"
        }
        let data = try await request("activity_quotes", query: [
            URLQueryItem(name: "activity_id", value: list(postIDs)),
            URLQueryItem(name: "select", value: "activity_id,quoted_activity_id"),
        ])
        let links = try decoder.decode([QuoteRow].self, from: data)
        let wanted = Set(links.compactMap(\.quoted_activity_id))
        var found: [UUID: Activity] = [:]
        if !wanted.isEmpty {
            // Through the feed's view, so a hidden or blocked author's post
            // comes back as nothing and the card says unavailable.
            let items = try await page([URLQueryItem(name: "id", value: list(wanted))],
                                       limit: wanted.count + 1).items
            for item in items { found[item.id] = item }
        }
        var result: [UUID: QuotedPost] = [:]
        for link in links {
            result[link.activity_id] = link.quoted_activity_id.flatMap { found[$0] }.map(QuotedPost.post)
                ?? .unavailable
        }
        return result
    }

    private struct ViewReport: Encodable {
        var p_posts: [UUID]
        var p_comments: [UUID]
    }

    private struct ViewCountRow: Decodable {
        var id: UUID
        var views: Int
    }

    func recordViews(posts: [UUID], comments: [UUID]) async throws {
        let body = try JSONEncoder().encode(ViewReport(p_posts: posts, p_comments: comments))
        _ = try await request("rpc/record_views", method: "POST", body: body)
    }

    func viewCounts(posts: [UUID]) async throws -> [UUID: Int] {
        let rows: [ViewCountRow] = try await rpc("post_view_counts", params: ["p_ids": posts.map(\.uuidString)])
        return Dictionary(rows.map { ($0.id, $0.views) }, uniquingKeysWith: max)
    }

    func setLiked(_ liked: Bool, commentID: UUID) async throws {
        try await setReaction("activity_comment_likes", on: commentID, present: liked, key: "comment_id")
    }

    private func setReaction(_ table: String, on activityID: UUID, present: Bool,
                             key: String = "activity_id") async throws {
        if present {
            let body = try JSONSerialization.data(withJSONObject: [
                key: activityID.uuidString,
                "user_id": currentUserID.uuidString,
            ])
            // A duplicate is not an error (the user already reacted), so the
            // server skips it; anything else is, and the caller rolls back.
            _ = try await request(table, method: "POST", body: body,
                                  headers: ["Prefer": "resolution=ignore-duplicates"])
        } else {
            _ = try await request(table, method: "DELETE", query: [
                URLQueryItem(name: key, value: "eq.\(activityID.uuidString)"),
                URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            ])
        }
    }

    func currentProfile() async throws -> UserProfile {
        try await profile(currentUserID)
    }

    /// A wall's owner as an `ActivityActor`, to attribute the reposts on it.
    ///
    /// Only the viewer's own is cached — that is the wall opened over and over,
    /// and the alternative is a profile request per visit. `hintedBy` usually
    /// makes even the first one free: a wall almost always contains something
    /// its owner wrote.
    private var cachedSelfActor: ActivityActor?

    private func wallActor(for userID: UUID, hintedBy items: [Activity]) async -> ActivityActor? {
        let isSelf = userID == currentUserID
        // Checked against the id: after a sign-out the cache is somebody
        // else's, and their name would head the next person's Reposts lane.
        if isSelf, let cachedSelfActor, cachedSelfActor.id == userID { return cachedSelfActor }
        if let found = items.first(where: { $0.actor.id == userID })?.actor {
            if isSelf { cachedSelfActor = found }
            return found
        }
        guard let profile = try? await profile(userID) else { return nil }
        let actor = ActivityActor(id: profile.id,
                                  displayName: profile.displayName,
                                  handle: profile.handle,
                                  avatarURL: profile.avatarURL)
        if isSelf { cachedSelfActor = actor }
        return actor
    }

    func profile(_ id: UUID) async throws -> UserProfile {
        let data = try await request("profiles_with_stats", query: [
            URLQueryItem(name: "id", value: "eq.\(id.uuidString)"),
        ])
        guard let row = try decoder.decode([ProfileRow].self, from: data).first else {
            throw BackendError.notFound
        }
        var profile = row.asProfile()
        if id != currentUserID {
            // Only the follow button reads this. A hiccup on this second
            // request used to throw the whole profile away, and the callers'
            // `try?` turned that into a planter row with no name or avatar.
            // The profile itself is already in hand, so a miss here reads as
            // "not following" and cancellation still propagates.
            do {
                let follows = try await request("follows", query: [
                    URLQueryItem(name: "select", value: "id"),
                    URLQueryItem(name: "follower_id", value: "eq.\(currentUserID.uuidString)"),
                    URLQueryItem(name: "followee_id", value: "eq.\(id.uuidString)"),
                ])
                let rows = (try? decoder.decode([[String: UUID]].self, from: follows)) ?? []
                profile.isFollowedByMe = !rows.isEmpty
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                profile.isFollowedByMe = false
            }
        }
        return profile
    }

    func updateProfile(_ profile: UserProfile) async throws {
        cachedSelfActor = nil   // handle, name and avatar all live on it
        // Everything on a profile that another person reads.
        try ObjectionableText.checkHandle(profile.handle)
        try ObjectionableText.check(profile.displayName, profile.bio,
                                    profile.website?.absoluteString, profile.location)
        // TODO(media): profile photos currently live in the app container, so
        // their file URLs mean nothing to another device. Only remote URLs are
        // written here; a `RemoteProfileMediaStore` on the auth service is the
        // missing half — it uploads the JPEG and hands back an https URL.
        let body = try JSONEncoder().encode(ProfilePatch(profile))
        _ = try await request("profiles", method: "PATCH",
                              query: [URLQueryItem(name: "id", value: "eq.\(profile.id.uuidString)")],
                              body: body)
    }

    // MARK: - Marker skins

    func ownedMarkerSkins() async throws -> Set<MarkerSkin> {
        struct Row: Decodable { var skin_id: String }
        let data = try await request("user_marker_skins", query: [
            URLQueryItem(name: "select", value: "skin_id"),
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)")
        ])
        return Set(try decoder.decode([Row].self, from: data).map { MarkerSkin(rawValue: $0.skin_id) })
    }

    func equipMarkerSkin(_ skin: MarkerSkin, shape: MarkerShape) async throws {
        struct Body: Encodable { var skin: String; var shape: String }
        do {
            let _: String = try await rpc("equip_marker_skin", body: Body(skin: skin.rawValue, shape: shape.rawValue))
        } catch {
            // A server without 031 only knows the retired ID; equip by that instead.
            guard let retired = MarkerSkin.retiredID(for: skin) else { throw error }
            let _: String = try await rpc("equip_marker_skin", body: Body(skin: retired, shape: shape.rawValue))
        }
    }

    // MARK: - Moderation

    func setBlocked(_ blocked: Bool, userID: UUID) async throws {
        try await setRestriction("user_blocks", column: "blocker_id", other: "blocked_id",
                                 userID: userID, present: blocked)
    }

    func setMuted(_ muted: Bool, userID: UUID) async throws {
        try await setRestriction("user_mutes", column: "muter_id", other: "muted_id",
                                 userID: userID, present: muted)
    }

    private func setRestriction(_ table: String, column: String, other: String,
                                userID: UUID, present: Bool) async throws {
        if present {
            let body = try JSONSerialization.data(withJSONObject: [
                column: currentUserID.uuidString,
                other: userID.uuidString,
            ])
            // Blocking twice is not an error — somebody tapping again on a
            // slow connection should not see a failure for getting what they
            // already asked for.
            _ = try await request(table, method: "POST", body: body,
                                  headers: ["Prefer": "resolution=ignore-duplicates"])
        } else {
            _ = try await request(table, method: "DELETE", query: [
                URLQueryItem(name: column, value: "eq.\(currentUserID.uuidString)"),
                URLQueryItem(name: other, value: "eq.\(userID.uuidString)"),
            ])
        }
    }

    func moderationState(for userID: UUID) async throws -> ModerationState {
        // RLS limits both tables to the viewer's own rows, so an empty result
        // means "I have not done this", never "somebody else has".
        async let blocks = request("user_blocks", query: [
            URLQueryItem(name: "select", value: "blocked_id"),
            URLQueryItem(name: "blocker_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "blocked_id", value: "eq.\(userID.uuidString)"),
        ])
        async let mutes = request("user_mutes", query: [
            URLQueryItem(name: "select", value: "muted_id"),
            URLQueryItem(name: "muter_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "muted_id", value: "eq.\(userID.uuidString)"),
        ])
        let blockRows = (try? JSONSerialization.jsonObject(with: try await blocks) as? [Any])?.count ?? 0
        let muteRows = (try? JSONSerialization.jsonObject(with: try await mutes) as? [Any])?.count ?? 0
        return ModerationState(isBlocked: blockRows > 0, isMuted: muteRows > 0)
    }

    func report(_ subject: ReportSubject, reason: ReportReason, detail: String?) async throws {
        var payload: [String: Any] = [
            "reporter_id": currentUserID.uuidString,
            "subject_kind": subject.kind,
            "subject_id": subject.id.uuidString,
            "reason": reason.rawValue,
        ]
        if let detail, !detail.isEmpty { payload["detail"] = detail }
        let body = try JSONSerialization.data(withJSONObject: payload)
        // Reporting the same thing twice is a no-op rather than an error: the
        // unique constraint is there to stop one person inflating a count, not
        // to scold them for tapping twice.
        _ = try await request("content_reports", method: "POST", body: body,
                              headers: ["Prefer": "resolution=ignore-duplicates"])
    }

    func restrictedUsers(muted: Bool) async throws -> [UserProfile] {
        let table = muted ? "user_mutes" : "user_blocks"
        let mine = muted ? "muter_id" : "blocker_id"
        let theirs = muted ? "muted_id" : "blocked_id"

        let data = try await request(table, query: [
            URLQueryItem(name: "select", value: theirs),
            URLQueryItem(name: mine, value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
        ])
        let rows = (try? decoder.decode([[String: UUID]].self, from: data)) ?? []
        let ids = rows.compactMap { $0[theirs] }
        guard !ids.isEmpty else { return [] }

        let list = ids.map(\.uuidString).joined(separator: ",")
        let profiles = try await request("profiles_with_stats", query: [
            URLQueryItem(name: "id", value: "in.(\(list))"),
        ])
        let decoded = (try? decoder.decode([ProfileRow].self, from: profiles)) ?? []
        let byID = Dictionary(decoded.map { ($0.id, $0.asProfile()) },
                              uniquingKeysWith: { first, _ in first })
        // In the order they were restricted, which is the order somebody
        // remembers doing it in.
        return ids.compactMap { byID[$0] }
    }

    func isHandleAvailable(_ handle: String) async throws -> Bool {
        let normalized = handle.lowercased()
        let data = try await request("profiles", query: [
            URLQueryItem(name: "select", value: "id"),
            // `ilike` rather than `eq`: the column is case-sensitive but a
            // handle is not, so "Denis" and "denis" must not both be free.
            // Escaped, because `_` is a one-character wildcard to `ilike`.
            URLQueryItem(name: "handle", value: "ilike.\(PeopleSearchQuery.literalPattern(normalized))"),
            URLQueryItem(name: "limit", value: "1"),
        ])
        let rows = ((try? JSONSerialization.jsonObject(with: data)) as? [Any]) ?? []
        // Your own handle is available to you — otherwise saving a profile
        // without changing the handle would report it as taken.
        if let first = rows.first as? [String: Any],
           let id = first["id"] as? String, id == currentUserID.uuidString {
            return true
        }
        return rows.isEmpty
    }

    // MARK: - Meadow+ (`MeadowPlusContract`)

    func myPlus() async throws -> PlusMembership {
        do {
            let rows: [PlusMembership] = try await rpc(MeadowPlusContract.myPlus, body: NoParams())
            return rows.first ?? .free
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported(MeadowPlusContract.myPlus)
        }
    }

    func setShowBadges(_ show: Bool) async throws {
        struct Body: Encodable { var show: Bool }
        do {
            _ = try await request("rpc/\(MeadowPlusContract.setShowBadges)", method: "POST",
                                  body: try JSONEncoder().encode(Body(show: show)))
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported(MeadowPlusContract.setShowBadges)
        }
    }

    /// Not PostgREST: the auth service holds Apple's root certificate and the
    /// write to `profiles.plus_status`, which no client role may touch.
    func syncPlusTransaction(jws: String) async throws -> PlusMembership {
        try await auth.syncPlus(jws: jws)
    }

    func follows(_ direction: FollowDirection, userID: UUID, limit: Int, offset: Int) async throws -> [UserProfile] {
        // Page the join table first, then hydrate — the schema has no FK for
        // PostgREST to embed across, so this stays two explicit queries.
        let (matchColumn, wantedColumn) = direction == .followers
            ? ("followee_id", "follower_id")
            : ("follower_id", "followee_id")

        let pageData = try await request("follows", query: [
            URLQueryItem(name: "select", value: wantedColumn),
            URLQueryItem(name: matchColumn, value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "offset", value: "\(offset)"),
        ])
        let rows = (try? decoder.decode([[String: UUID]].self, from: pageData)) ?? []
        let ids = rows.compactMap { $0[wantedColumn] }
        guard !ids.isEmpty else { return [] }

        let list = ids.map(\.uuidString).joined(separator: ",")
        let profileData = try await request("profiles_with_stats", query: [
            URLQueryItem(name: "id", value: "in.(\(list))"),
        ])
        let blocked = await blockedIDs()
        var profiles = try decoder.decode([ProfileRow].self, from: profileData)
            .map { $0.asProfile() }
            .filter { !blocked.contains($0.id) }

        // Which of them the viewer follows, in one query rather than one per
        // row. Without it every row read "Follow", even on your own list.
        let mineData = try await request("follows", query: [
            URLQueryItem(name: "select", value: "followee_id"),
            URLQueryItem(name: "follower_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "followee_id", value: "in.(\(list))"),
        ])
        let followed = Set(try decoder.decode([[String: UUID]].self, from: mineData).compactMap { $0["followee_id"] })
        for index in profiles.indices {
            profiles[index].isFollowedByMe = followed.contains(profiles[index].id)
        }

        // Preserve the follow table's ordering, which the `in.()` filter loses.
        let byID = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }

    func setFollowing(_ following: Bool, userID: UUID) async throws {
        if following {
            let body = try JSONSerialization.data(withJSONObject: [
                "follower_id": currentUserID.uuidString, "followee_id": userID.uuidString])
            // The key is `id`, so name the pair a duplicate collides on.
            _ = try await request("follows", method: "POST",
                                  query: [URLQueryItem(name: "on_conflict", value: "follower_id,followee_id")],
                                  body: body,
                                  headers: ["Prefer": "resolution=ignore-duplicates"])
        } else {
            _ = try await request("follows", method: "DELETE", query: [
                URLQueryItem(name: "follower_id", value: "eq.\(currentUserID.uuidString)"),
                URLQueryItem(name: "followee_id", value: "eq.\(userID.uuidString)"),
            ])
        }
    }

    func recentSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> [Seed] {
        // `seed_cards` rather than `garden_planted`, which has no limit and is
        // only ever the caller's own. A stranger's seeds come back with their
        // note withheld and their spot rounded; your own come back whole.
        var query = [
            URLQueryItem(name: "user_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor = Self.cursor(before) { query.append(cursor) }
        let data = try await request("seed_cards", query: query)
        return try decoder.decode([SeedRow].self, from: data).map { $0.asSeed() }
    }

    private struct CollectedRow: Decodable {
        var seed_id: UUID?
        var created_at: Date
    }

    func collectedSeeds(by userID: UUID, limit: Int, before: Date?) async throws -> CollectedSeedsPage {
        // The collection rows `activity_feed` has always carried, with its
        // blocks and moderation; `collections` itself is only the caller's own.
        var query = [
            URLQueryItem(name: "select", value: "seed_id,created_at"),
            URLQueryItem(name: "actor_id", value: "eq.\(userID.uuidString)"),
            URLQueryItem(name: "kind", value: "eq.collected"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "\(limit)"),
        ]
        if let cursor = Self.cursor(before) { query.append(cursor) }
        let data = try await request("activity_feed", query: query)
        let rows = try decoder.decode([CollectedRow].self, from: data)
        let cards = try await seedCards(ids: Set(rows.compactMap(\.seed_id)))
        let seeds = rows.compactMap { row -> Seed? in
            guard var seed = row.seed_id.flatMap({ cards[$0] }) else { return nil }
            seed.collectedAt = row.created_at
            return seed
        }
        return CollectedSeedsPage(seeds: seeds, next: rows.count == limit ? rows.last?.created_at : nil)
    }

    /// `created_at=lt.<date>` for paging backwards. Millisecond precision, so
    /// rows a fraction of a second apart are not skipped as one.
    private static func cursor(_ date: Date?) -> URLQueryItem? {
        guard let date else { return nil }
        return URLQueryItem(name: "created_at", value: "lt.\(cursorString(date))")
    }

    /// A page cursor: the last row's timestamp with milliseconds. Whole
    /// seconds would drop every row that shares the last row's second but
    /// did not fit on the page.
    private static func cursorString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    func activity(days: Int) async throws -> [DailyActivity] {
        // Simple client-side aggregation; move server-side when data grows.
        let (planted, collected) = try await gardenSeeds()
        let calendar = Calendar.current
        return (0..<days).reversed().map { offset in
            let day = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -offset, to: .now)!)
            return DailyActivity(
                date: day,
                planted: planted.filter { calendar.isDate($0.createdAt, inSameDayAs: day) }.count,
                collected: collected.filter { $0.collectedAt.map { calendar.isDate($0, inSameDayAs: day) } ?? false }.count)
        }
    }
}


/// One collapsed row of the `notifications` view.
private struct NotificationRow: Decodable {
    var kind: String
    var subject_kind: String
    var subject_id: UUID?
    var subject_title: String?
    var actor_count: Int
    var actors: [Actor]
    var last_event_at: Date
    var is_read: Bool

    struct Actor: Decodable {
        var id: UUID
        var display_name: String
        var handle: String
        var avatar_url: URL?
        var badge_kind: String?
    }

    /// Nil for a row this build does not understand — a server that learns a
    /// new notification kind before the app does must not break the inbox for
    /// everything else in the page.
    func asNotification() -> MeadowNotification? {
        guard let kind = decodedKind, let subject = decodedSubject else { return nil }
        return MeadowNotification(
            kind: kind,
            subject: subject,
            actors: actors.map {
                ActivityActor(id: $0.id, displayName: $0.display_name,
                              handle: $0.handle, avatarURL: $0.avatar_url,
                              plusBadge: $0.badge_kind.flatMap(PlusBadgeKind.init(rawValue:)))
            },
            actorCount: actor_count,
            lastEventAt: last_event_at,
            isRead: is_read)
    }

    private var decodedKind: MeadowNotification.Kind? { MeadowNotification.Kind(key: kind) }

    private var decodedSubject: MeadowNotification.Subject? {
        MeadowNotification.Subject(wireKind: subject_kind, id: subject_id, title: subject_title)
    }
}
