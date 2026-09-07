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
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    /// Stand-in id while signed out. Nothing writable accepts it — RLS compares
    /// the JWT's `sub` claim, and an anonymous request carries none.
    private static let anonymousID = UUID(uuidString: "00000000-0000-0000-0000-000000000000")!

    init(auth: any MeadowAuth) throws {
        guard APIConfig.isConfigured, let url = URL(string: APIConfig.apiURL) else {
            throw BackendError.notConfigured(
                "No backend configured. Fill in APIConfig in MeadowAuth.swift, then deploy services/meadow on the server.")
        }
        baseURL = url
        self.auth = auth

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { d in
            let raw = try d.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: raw) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: raw) ?? .now
        }
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    // MARK: - HTTP plumbing

    private func request(_ path: String, method: String = "GET", query: [URLQueryItem] = [], body: Data? = nil) async throws -> Data {
        // Standalone PostgREST serves tables at the root — there is no
        // `/rest/v1` prefix outside Supabase's gateway.
        var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }

        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")

        // Signed-out reads still work: PostgREST falls back to the `anon` role,
        // which RLS limits to public content.
        if let token = try? await auth.postgrestToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let detail = (json?["message"] as? String)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \((response as? HTTPURLResponse)?.statusCode ?? 0)"
            throw BackendError.network(detail)
        }
        return data
    }

    private func rpc<T: Decodable>(_ name: String, params: [String: Any]) async throws -> T {
        let body = try JSONSerialization.data(withJSONObject: params)
        let data = try await request("rpc/\(name)", method: "POST", body: body)
        return try decoder.decode(T.self, from: data)
    }

    // MARK: - Row payloads

    private struct SeedRow: Codable {
        var id: UUID
        var user_id: UUID
        var provider: String?
        var provider_track_id: String
        var track_name: String
        var artist_name: String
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

        func asSeed() -> Seed {
            var seed = Seed(
                id: id,
                planterID: user_id,
                track: MusicTrack(
                    provider: MusicProviderKind(rawValue: provider ?? "") ?? .previewCatalog,
                    providerTrackID: provider_track_id,
                    title: track_name,
                    artistName: artist_name,
                    albumName: album_name,
                    artworkURL: album_art_url.flatMap(URL.init(string:)),
                    previewURL: preview_url.flatMap(URL.init(string:)),
                    genre: genre,
                    durationMillis: nil,
                    externalURL: nil),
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
            return seed
        }
    }

    private struct ProfileRow: Codable {
        var id: UUID
        var handle: String
        var display_name: String
        var bio: String?
        var avatar_url: String?
        var banner_url: String?
        var marker_skin: String?
        var created_at: Date
        var follower_count: Int?
        var following_count: Int?
        var seeds_planted: Int?
        var seeds_collected: Int?

        func asProfile() -> UserProfile {
            UserProfile(
                id: id,
                handle: handle,
                displayName: display_name,
                bio: bio ?? "",
                avatarURL: avatar_url.flatMap(URL.init(string:)),
                bannerURL: banner_url.flatMap(URL.init(string:)),
                markerSkin: MarkerSkin(rawValue: marker_skin ?? "") ?? .classic,
                joinedAt: created_at,
                followerCount: follower_count ?? 0,
                followingCount: following_count ?? 0,
                seedsPlanted: seeds_planted ?? 0,
                seedsCollected: seeds_collected ?? 0)
        }
    }

    private struct CommentRow: Codable {
        var id: UUID
        var seed_id: UUID
        var user_id: UUID
        var author_handle: String?
        var author_display_name: String?
        var text: String
        var created_at: Date

        func asComment() -> SeedComment {
            SeedComment(
                id: id, seedID: seed_id, authorID: user_id,
                authorHandle: author_handle ?? "someone",
                authorDisplayName: author_display_name ?? "Someone",
                authorAvatarURL: nil,
                text: text, createdAt: created_at)
        }
    }

    // MARK: - MeadowBackend

    func bootstrap(around coordinate: CLLocationCoordinate2D?, places: [Place]) async {
        // Ensure a profile row exists for this device identity.
        let payload: [String: Any] = [
            "id": currentUserID.uuidString,
            "handle": "wanderer-\(currentUserID.uuidString.prefix(4).lowercased())",
            "display_name": "Wanderer",
        ]
        if let body = try? JSONSerialization.data(withJSONObject: payload) {
            _ = try? await request("profiles", method: "POST",
                                   query: [URLQueryItem(name: "on_conflict", value: "id")],
                                   body: body)
        }
    }

    func nearbySeeds(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Seed] {
        let rows: [SeedRow] = try await rpc("nearby_seeds_v2", params: [
            "in_lat": coordinate.latitude,
            "in_lng": coordinate.longitude,
            "in_radius_meters": radius,
            "in_user_id": currentUserID.uuidString,
        ])
        return rows.map { $0.asSeed() }
    }

    func gardenSeeds() async throws -> (planted: [Seed], collected: [Seed]) {
        let plantedRows: [SeedRow] = try await rpc("garden_planted", params: ["in_user_id": currentUserID.uuidString])
        let collectedRows: [SeedRow] = try await rpc("garden_collected", params: ["in_user_id": currentUserID.uuidString])
        return (plantedRows.map { $0.asSeed() }, collectedRows.map { $0.asSeed() })
    }

    func plantSeed(track: MusicTrack, message: String?, at location: WriteLocation, lifetime: TimeInterval) async throws -> Seed {
        let coordinate = CLLocationCoordinate2D(latitude: location.latitude,
                                                longitude: location.longitude)
        // `place_ids` is a text[] with a GIN index server-side, so a feed
        // scoped to any level in the chain stays one indexed lookup. Assignment
        // moves to `ST_Contains` against the boundary table once that ships;
        // the client keeps sending the chain until then.
        let payload: [String: Any] = [
            "place_ids": location.placeIDs,
            "place_name": location.placeName as Any,
            "user_id": currentUserID.uuidString,
            "provider": track.provider.rawValue,
            "provider_track_id": track.providerTrackID,
            "track_name": track.title,
            "artist_name": track.artistName,
            "album_name": track.albumName as Any,
            "album_art_url": track.artworkURL?.absoluteString as Any,
            "preview_url": track.previewURL?.absoluteString as Any,
            "genre": track.genre as Any,
            "message": message as Any,
            "location": "POINT(\(coordinate.longitude) \(coordinate.latitude))",
            "expires_at": ISO8601DateFormatter().string(from: Date.now.addingTimeInterval(lifetime)),
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let data = try await request("seeds", method: "POST", body: body)
        guard let row = try decoder.decode([SeedRow].self, from: data).first else {
            throw BackendError.network("Insert returned no row.")
        }
        return row.asSeed()
    }

    func collect(_ seedID: UUID) async throws -> CollectResult {
        let payload = ["user_id": currentUserID.uuidString, "seed_id": seedID.uuidString]
        let body = try JSONSerialization.data(withJSONObject: payload)
        do {
            _ = try await request("collections", method: "POST", body: body)
            return .collected
        } catch BackendError.network(let detail) where detail.contains("23505") {
            return .alreadyCollected // unique(user_id, seed_id) violation
        }
    }

    func plantsThisWeek() async throws -> Int {
        let iso = ISO8601DateFormatter().string(from: QuestFactory.currentWeekStart)
        let data = try await request("seeds", query: [
            URLQueryItem(name: "select", value: "id"),
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "created_at", value: "gte.\(iso)"),
        ])
        return (try decoder.decode([[String: UUID]].self, from: data)).count
    }

    func setLiked(_ liked: Bool, seedID: UUID) async throws {
        if liked {
            let body = try JSONSerialization.data(withJSONObject: [
                "user_id": currentUserID.uuidString, "seed_id": seedID.uuidString])
            _ = try? await request("seed_likes", method: "POST", body: body)
        } else {
            _ = try await request("seed_likes", method: "DELETE", query: [
                URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
                URLQueryItem(name: "seed_id", value: "eq.\(seedID.uuidString)"),
            ])
        }
    }

    func comments(for seedID: UUID) async throws -> [SeedComment] {
        let data = try await request("seed_comments_with_authors", query: [
            URLQueryItem(name: "seed_id", value: "eq.\(seedID.uuidString)"),
            URLQueryItem(name: "order", value: "created_at.asc"),
        ])
        return try decoder.decode([CommentRow].self, from: data).map { $0.asComment() }
    }

    func addComment(_ text: String, to seedID: UUID) async throws -> SeedComment {
        let body = try JSONSerialization.data(withJSONObject: [
            "user_id": currentUserID.uuidString,
            "seed_id": seedID.uuidString,
            "text": text,
        ])
        let data = try await request("seed_comments", method: "POST", body: body)
        guard let row = try decoder.decode([CommentRow].self, from: data).first else {
            throw BackendError.network("Insert returned no row.")
        }
        return row.asComment()
    }

    func likesGivenThisWeek() async throws -> Int {
        let iso = ISO8601DateFormatter().string(from: QuestFactory.currentWeekStart)
        let data = try await request("seed_likes", query: [
            URLQueryItem(name: "select", value: "seed_id"),
            URLQueryItem(name: "user_id", value: "eq.\(currentUserID.uuidString)"),
            URLQueryItem(name: "created_at", value: "gte.\(iso)"),
        ])
        return (try decoder.decode([[String: UUID]].self, from: data)).count
    }

    // MARK: - Feed
    //
    // Not yet. The `activity` table, its `created_at` index and the follow /
    // nearby views land with the backend pass. These return empty and accept
    // writes silently rather than throwing, so a build pointed at Postgres
    // shows a blank feed instead of an error screen.

    func activityFeed(scope: FeedScope, place: Place?, after cursor: String?, limit: Int) async throws -> ActivityPage {
        ActivityPage(items: [], nextCursor: nil)
    }

    @discardableResult
    func post(_ body: String, media: [PostMedia], seedID: UUID?, at location: WriteLocation?) async throws -> Activity {
        throw MeadowBackendError.unsupported("Posting needs the activity table, which isn't deployed yet.")
    }

    func activity(by userID: UUID, lane: ActivityLane, limit: Int) async throws -> [Activity] { [] }
    func searchActivity(_ query: String, limit: Int) async throws -> [Activity] { [] }
    func setReposted(_ reposted: Bool, activityID: UUID) async throws {}

    /// Only seeds have a likes table so far. Once activities are a row of their
    /// own this writes there instead, and the seed branch goes away.
    func setLiked(_ liked: Bool, activityID: UUID) async throws {
        try await setLiked(liked, seedID: activityID)
    }

    func currentProfile() async throws -> UserProfile {
        try await profile(currentUserID)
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
            let follows = try await request("follows", query: [
                URLQueryItem(name: "select", value: "id"),
                URLQueryItem(name: "follower_id", value: "eq.\(currentUserID.uuidString)"),
                URLQueryItem(name: "followee_id", value: "eq.\(id.uuidString)"),
            ])
            let rows = (try? decoder.decode([[String: UUID]].self, from: follows)) ?? []
            profile.isFollowedByMe = !rows.isEmpty
        }
        return profile
    }

    func updateProfile(_ profile: UserProfile) async throws {
        // TODO(media): profile photos currently live in the app container, so
        // their file URLs mean nothing to another device. Only remote URLs are
        // written here; a Supabase Storage `ProfileMediaStore` adapter is the
        // missing half — it uploads the JPEG and hands back an https URL.
        let payload: [String: Any] = [
            "handle": profile.handle,
            "display_name": profile.displayName,
            "bio": profile.bio,
            "avatar_url": Self.remoteURLString(profile.avatarURL),
            "banner_url": Self.remoteURLString(profile.bannerURL),
            "marker_skin": profile.markerSkin.rawValue,
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await request("profiles", method: "PATCH",
                              query: [URLQueryItem(name: "id", value: "eq.\(profile.id.uuidString)")],
                              body: body)
    }

    private static func remoteURLString(_ url: URL?) -> Any {
        guard let url, !url.isFileURL else { return NSNull() }
        return url.absoluteString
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
        let profiles = try decoder.decode([ProfileRow].self, from: profileData).map { $0.asProfile() }

        // Preserve the follow table's ordering, which the `in.()` filter loses.
        let byID = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }

    func setFollowing(_ following: Bool, userID: UUID) async throws {
        if following {
            let body = try JSONSerialization.data(withJSONObject: [
                "follower_id": currentUserID.uuidString, "followee_id": userID.uuidString])
            _ = try? await request("follows", method: "POST", body: body)
        } else {
            _ = try await request("follows", method: "DELETE", query: [
                URLQueryItem(name: "follower_id", value: "eq.\(currentUserID.uuidString)"),
                URLQueryItem(name: "followee_id", value: "eq.\(userID.uuidString)"),
            ])
        }
    }

    func recentSeeds(by userID: UUID, limit: Int) async throws -> [Seed] {
        let rows: [SeedRow] = try await rpc("garden_planted", params: ["in_user_id": userID.uuidString])
        return Array(rows.map { $0.asSeed() }.prefix(limit))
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
