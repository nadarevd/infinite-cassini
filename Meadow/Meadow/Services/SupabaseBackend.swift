import Foundation
import CoreLocation

/// Configuration for the real backend. Leave `url` empty to run on the mock.
/// When you're ready: run `supabase/migration.sql` in your Supabase SQL editor,
/// fill these two values in, and flip "Backend" in Settings → Developer.
enum SupabaseConfig {
    static let url = ""      // e.g. "https://abcdefg.supabase.co"
    static let anonKey = ""

    static var isConfigured: Bool { !url.isEmpty && !anonKey.isEmpty }
}

/// PostgREST adapter for the schema in `supabase/migration.sql` — the same
/// Supabase project sound-seed uses, extended with profiles, likes, comments
/// and follows. Zero third-party dependencies: plain URLSession.
///
/// TODO(auth): Spotify OAuth is gone with the provider switch; the natural
/// replacement is Supabase Auth with Sign in with Apple. Until that lands this
/// adapter authenticates as the anon role and relies on the permissive
/// development policies created by the migration (clearly marked DEV ONLY).
@MainActor
final class SupabaseBackend: MeadowBackend {

    let currentUserID: UUID

    private let baseURL: URL
    private let anonKey: String
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init() throws {
        guard SupabaseConfig.isConfigured, let url = URL(string: SupabaseConfig.url) else {
            throw BackendError.notConfigured(
                "Supabase isn't configured. Fill in SupabaseConfig in SupabaseBackend.swift and run supabase/migration.sql first.")
        }
        baseURL = url
        anonKey = SupabaseConfig.anonKey

        // Stable per-install identity until real auth lands.
        if let stored = UserDefaults.standard.string(forKey: "meadow.devUserID"),
           let id = UUID(uuidString: stored) {
            currentUserID = id
        } else {
            let id = UUID()
            UserDefaults.standard.set(id.uuidString, forKey: "meadow.devUserID")
            currentUserID = id
        }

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
        var components = URLComponents(url: baseURL.appendingPathComponent("rest/v1/\(path)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }

        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        request.httpBody = body
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(anonKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=representation", forHTTPHeaderField: "Prefer")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? "unknown"
            throw BackendError.network("Supabase error: \(detail)")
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
        var avatar_symbol: String?
        var banner_style: String?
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
                avatarSymbol: avatar_symbol ?? "person.fill",
                avatarURL: nil,
                bannerStyle: BannerStyle(rawValue: banner_style ?? "") ?? .meadow,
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
                authorAvatarSymbol: "person.fill",
                text: text, createdAt: created_at)
        }
    }

    // MARK: - MeadowBackend

    func bootstrap(around coordinate: CLLocationCoordinate2D?) async {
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

    func plantSeed(track: MusicTrack, message: String?, at coordinate: CLLocationCoordinate2D, lifetime: TimeInterval) async throws -> Seed {
        let payload: [String: Any] = [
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
        let payload: [String: Any] = [
            "handle": profile.handle,
            "display_name": profile.displayName,
            "bio": profile.bio,
            "avatar_symbol": profile.avatarSymbol,
            "banner_style": profile.bannerStyle.rawValue,
            "marker_skin": profile.markerSkin.rawValue,
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        _ = try await request("profiles", method: "PATCH",
                              query: [URLQueryItem(name: "id", value: "eq.\(profile.id.uuidString)")],
                              body: body)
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
