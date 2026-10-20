#if DEBUG
import Foundation
import CoreLocation

/// The demo world: a handful of believable planters and seed blueprints.
/// Blueprints hold a search query instead of hardcoded track data — at first
/// launch the mock backend resolves each against the free preview catalog so
/// every demo seed has live artwork and a playable 30s preview. If offline,
/// fallback metadata is used and previews are simply unavailable.
enum MockFixtures {

    // MARK: - Personas

    /// The demo world's planters wear nameplates, so the player and
    /// profiles show them: personas in order, every fourth one plain.
    static func demoNameplate(for id: UUID) -> String? {
        guard let index = personas.firstIndex(where: { $0.id == id }), index % 4 != 3 else { return nil }
        let ids = ["sunset", "toronto", "aurora", "meadow", "chicago", "snowfall", "rain", "newyork"]
        return ids[index % ids.count]
    }

    static let personas: [UserProfile] = [
        UserProfile(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            handle: "torontomusiclover", displayName: "Riya",
            bio: "Leaving songs around College Park like breadcrumbs. Indie + K-pop.",
            avatarURL: demoPhoto("1544005313-94ddf0286df2", width: 320),
            website: URL(string: "https://www.riyaplays.ca/mixes"),
            location: "College Park, Toronto",
            markerSkin: .cherryBlossom,
            joinedAt: .now.addingTimeInterval(-90 * 24 * 3600),
            followerCount: 214, followingCount: 180, seedsPlanted: 42, seedsCollected: 130),
        UserProfile(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            handle: "northyorkbeats", displayName: "Marcus",
            bio: "House sets and boom bap. If you found my seed at a bus stop, hi.",
            avatarURL: demoPhoto("1507003211169-0a1dd7228f2d", width: 320),
            location: "North York",
            markerSkin: .vinyl,
            joinedAt: .now.addingTimeInterval(-200 * 24 * 3600),
            isPremium: true,
            followerCount: 1023, followingCount: 340, seedsPlanted: 188, seedsCollected: 402),
        UserProfile(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            handle: "scarboroughsounds", displayName: "Dee",
            bio: "Golden-era R&B only. Respect the classics.",
            avatarURL: demoPhoto("1531123897727-8f129e1688ce", width: 320),
            markerSkin: .metallicGold, markerShape: .square,
            joinedAt: .now.addingTimeInterval(-45 * 24 * 3600),
            followerCount: 88, followingCount: 61, seedsPlanted: 17, seedsCollected: 54),
        UserProfile(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            handle: "patiowave", displayName: "Jules",
            bio: "Songs for patios, streetcars and long walks west.",
            avatarURL: demoPhoto("1517841905240-472988babdf9", width: 320),
            markerSkin: .liquidGlass,
            joinedAt: .now.addingTimeInterval(-30 * 24 * 3600),
            followerCount: 45, followingCount: 132, seedsPlanted: 9, seedsCollected: 77),
    ]

    // MARK: - Demo photos

    /// Real photographs for avatars and posts, hotlinked from Unsplash (free to
    /// use under the Unsplash License). Remote URLs pass straight through
    /// `ProfileMediaFiles.resolve`, so nothing is bundled into the app.
    ///
    /// A copy named `demo-<id>-<width>x<height>.jpg` already in the media
    /// directory wins over the network: a simulator behind a TLS-inspecting
    /// proxy cannot reach Unsplash, but a file dropped into its container can
    /// always be read.
    static func demoPhoto(_ id: String, width: Int, height: Int? = nil) -> URL {
        let name = "demo-\(id)-\(width)x\(height ?? width).jpg"
        if let directory = try? ProfileMediaFiles.directory(),
           FileManager.default.fileExists(atPath: directory.appending(path: name).path) {
            return directory.appending(path: name)
        }
        var query = "w=\(width)&fit=crop&q=80&fm=jpg"
        query += "&h=\(height ?? width)"
        return URL(string: "https://images.unsplash.com/photo-\(id)?\(query)")!
    }

    static let crowdPortraits = [
        "1494790108377-be9c29b29330", "1500648767791-00dcc994a43e", "1438761681033-6461ffad8d80",
        "1534528741775-53994a69daeb", "1506794778202-cad84cf45f1d", "1524504388940-b1c1722653e1",
    ]

    /// Post photos: live music, the city, and the green places seeds get left in.
    static let postPhotos = [
        "1470229722913-7c0e2dbbafd3", "1506157786151-b8491531f063", "1441974231531-c6227db76b6e",
        "1490750967868-88aa4486c946", "1517457373958-b7bdd4587205", "1459749411175-04bf5292ceea",
        "1500382017468-9049fed747ef", "1501386761578-eac5c94b800a", "1502082553048-f009c37129b9",
        "1493225457124-a3eb161ffa5f",
    ]

    // MARK: - Crowd

    /// A larger, deterministic cast used to populate follower/following lists
    /// so paging is exercisable against the mock. IDs are derived from the
    /// index so a profile tapped in a list still resolves on the next launch.
    static let crowd: [UserProfile] = {
        let names = ["Ana", "Bilal", "Cass", "Devon", "Emiko", "Farid", "Gia", "Hugo",
                     "Imani", "Jonas", "Kira", "Leo", "Mina", "Noor", "Oskar", "Priya",
                     "Quinn", "Rosa", "Sami", "Tariq", "Uma", "Vik", "Wren", "Xiu",
                     "Yara", "Zane", "Adaeze", "Bo", "Colm", "Dara"]
        let handleParts = ["vinyl", "dusk", "transit", "rooftop", "cassette", "harbour",
                           "lowfi", "midnight", "ravine", "streetcar", "corner", "静"]
        let bios = [
            "Leaving songs where I find good coffee.",
            "Mostly basslines and long walks.",
            "Ask me about the B-side.",
            "Planting one song a day until I run out.",
            "",
        ]

        return (0..<names.count).map { index in
            let id = UUID(uuidString: String(format: "a0000000-0000-4000-8000-%012d", index))!
            return UserProfile(
                id: id,
                handle: "\(handleParts[index % handleParts.count])\(names[index].lowercased())",
                displayName: names[index],
                bio: bios[index % bios.count],
                avatarURL: demoPhoto(crowdPortraits[index % crowdPortraits.count], width: 320),
                bannerURL: nil,
                // Every skin and both shapes appear on the demo map.
                markerSkin: MarkerSkinCatalog.bundled.skins[index % MarkerSkinCatalog.bundled.skins.count].id,
                markerShape: index % 3 == 2 ? .square : .circle,
                joinedAt: .now.addingTimeInterval(-Double(20 + index * 9) * 24 * 3600),
                followerCount: 12 + index * 37,
                followingCount: 8 + index * 13,
                seedsPlanted: index * 3,
                seedsCollected: 5 + index * 7)
        }
    }()

    // MARK: - Seed blueprints

    struct SeedBlueprint {
        var query: String
        var fallbackTitle: String
        var fallbackArtist: String
        var fallbackGenre: String
        var message: String?
        var personaIndex: Int
        /// Offset from the anchor coordinate, in meters (east, north).
        var offsetMeters: (east: Double, north: Double)
        var ageHours: Double
        var pickUps: Int
        var likes: Int
    }

    /// Scattered within walking distance of wherever the app first launches,
    /// so testing works in Toronto or anywhere else.
    static let nearbyBlueprints: [SeedBlueprint] = [
        SeedBlueprint(query: "Mr. Brightside The Killers", fallbackTitle: "Mr. Brightside", fallbackArtist: "The Killers", fallbackGenre: "Alternative",
                      message: "Everyone knows the words. Everyone. 🎸", personaIndex: 0,
                      offsetMeters: (60, 45), ageHours: 2, pickUps: 4, likes: 6),
        SeedBlueprint(query: "Passionfruit Drake", fallbackTitle: "Passionfruit", fallbackArtist: "Drake", fallbackGenre: "Hip-Hop/Rap",
                      message: "A hometown one. Play it walking south.", personaIndex: 1,
                      offsetMeters: (-90, 20), ageHours: 26, pickUps: 11, likes: 14),
        SeedBlueprint(query: "Dreams Fleetwood Mac", fallbackTitle: "Dreams", fallbackArtist: "Fleetwood Mac", fallbackGenre: "Rock",
                      message: "Thunder only happens when it's raining ⛈️", personaIndex: 3,
                      offsetMeters: (140, -60), ageHours: 50, pickUps: 8, likes: 9),
        SeedBlueprint(query: "Nights Frank Ocean", fallbackTitle: "Nights", fallbackArtist: "Frank Ocean", fallbackGenre: "R&B/Soul",
                      message: "Wait for the beat switch. Trust.", personaIndex: 2,
                      offsetMeters: (-40, -120), ageHours: 12, pickUps: 15, likes: 22),
        SeedBlueprint(query: "Kill Bill SZA", fallbackTitle: "Kill Bill", fallbackArtist: "SZA", fallbackGenre: "R&B/Soul",
                      message: nil, personaIndex: 0,
                      offsetMeters: (110, 130), ageHours: 5, pickUps: 2, likes: 3),
        SeedBlueprint(query: "Midnight City M83", fallbackTitle: "Midnight City", fallbackArtist: "M83", fallbackGenre: "Electronic",
                      message: "For the walk home after dark 🌃", personaIndex: 1,
                      offsetMeters: (-150, -30), ageHours: 70, pickUps: 19, likes: 25),
        SeedBlueprint(query: "Feels Like We Only Go Backwards Tame Impala", fallbackTitle: "Feels Like We Only Go Backwards", fallbackArtist: "Tame Impala", fallbackGenre: "Alternative",
                      message: "Left this by the coffee shop with the good muffins.", personaIndex: 3,
                      offsetMeters: (30, 170), ageHours: 8, pickUps: 6, likes: 5),
        SeedBlueprint(query: "Redbone Childish Gambino", fallbackTitle: "Redbone", fallbackArtist: "Childish Gambino", fallbackGenre: "R&B/Soul",
                      message: "Stay woke 👁️", personaIndex: 2,
                      offsetMeters: (-70, 90), ageHours: 33, pickUps: 9, likes: 11),
        SeedBlueprint(query: "Super Shy NewJeans", fallbackTitle: "Super Shy", fallbackArtist: "NewJeans", fallbackGenre: "K-Pop",
                      message: "This one is a mood-lifter, promise.", personaIndex: 0,
                      offsetMeters: (180, 10), ageHours: 15, pickUps: 7, likes: 13),
        SeedBlueprint(query: "The Less I Know The Better Tame Impala", fallbackTitle: "The Less I Know The Better", fallbackArtist: "Tame Impala", fallbackGenre: "Alternative",
                      message: nil, personaIndex: 1,
                      offsetMeters: (-20, 220), ageHours: 90, pickUps: 27, likes: 31),
        SeedBlueprint(query: "About You The 1975", fallbackTitle: "About You", fallbackArtist: "The 1975", fallbackGenre: "Alternative",
                      message: "If you get it, you get it.", personaIndex: 3,
                      offsetMeters: (220, -110), ageHours: 40, pickUps: 12, likes: 18),
        SeedBlueprint(query: "Essence Wizkid Tems", fallbackTitle: "Essence", fallbackArtist: "Wizkid feat. Tems", fallbackGenre: "Afrobeats",
                      message: "Summer in a song ☀️", personaIndex: 2,
                      offsetMeters: (-190, 150), ageHours: 20, pickUps: 10, likes: 16),
    ]

    /// The official account, as `curator.sh grant` makes it on the server.
    /// Not a persona: personas are persisted with the demo world, and a
    /// world saved before curators existed would never learn about this one.
    /// No photo, so it shows the Meadow mark like any photoless account.
    static let meadowCurator = UserProfile(
        // "MEADOW" in hex, then a fixed tail: stable across launches.
        id: UUID(uuid: (0x4d, 0x45, 0x41, 0x44, 0x4f, 0x57, 0x40, 0x00, 0x80, 0x00, 0, 0, 0, 0, 0, 0x01)),
        handle: "meadow", displayName: "Meadow",
        bio: "Songs picked by the Meadow team, planted around downtown Toronto.",
        joinedAt: .now.addingTimeInterval(-120 * 24 * 3600),
        isCurator: true, isOfficial: true,
        followerCount: 2_480, followingCount: 0, seedsPlanted: 64, seedsCollected: 0)

    /// Meadow's own seeds in the demo world. Planted by `meadowCurator`;
    /// `personaIndex` is unused for these.
    static let curatedBlueprints: [SeedBlueprint] = [
        SeedBlueprint(query: "Harvest Moon Neil Young", fallbackTitle: "Harvest Moon",
                      fallbackArtist: "Neil Young", fallbackGenre: "Rock",
                      message: "Our pick for this corner. Welcome to Meadow.", personaIndex: 0,
                      offsetMeters: (-110, -60), ageHours: 6, pickUps: 21, likes: 30)
    ]

    /// Sample comments sprinkled on the busier demo seeds.
    static let commentTemplates: [(personaIndex: Int, text: String)] = [
        (1, "Picked this up on my lunch walk, instant add."),
        (0, "Whoever planted this has taste 🌱"),
        (3, "This block just got 10x better."),
        (2, "Been sleeping on this artist, thanks for the wake-up."),
        (1, "The full live set is at https://bandcamp.com if you want more."),
    ]

    static func fallbackTrack(for blueprint: SeedBlueprint) -> MusicTrack {
        MusicTrack(
            provider: .previewCatalog,
            providerTrackID: "fixture-\(blueprint.fallbackTitle.hashValue)",
            title: blueprint.fallbackTitle,
            artistName: blueprint.fallbackArtist,
            albumName: nil,
            artworkURL: nil,
            previewURL: nil,
            genre: blueprint.fallbackGenre,
            durationMillis: nil,
            externalURL: nil
        )
    }

    /// A seed already in the demo garden whose planter has since deleted their
    /// account, so the anonymous row can be seen without a server. Shaped the
    /// way the server returns one: no planter, no message, a tag in their place.
    static func anonymousCollectedSeed(near anchor: CLLocationCoordinate2D) -> Seed {
        let created = Date.now.addingTimeInterval(-30 * 3600)
        let coordinate = offset(anchor, east: 80, north: -80)
        return Seed(
            id: UUID(),
            planterID: nil,
            deletedAuthorTag: "3f9a1c07",
            track: MusicTrack(provider: .previewCatalog, providerTrackID: "fixture-anonymous",
                              title: "Holocene", artistName: "Bon Iver", albumName: nil,
                              artworkURL: nil, previewURL: nil, genre: "Alternative",
                              durationMillis: nil, externalURL: nil),
            message: nil,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            createdAt: created,
            expiresAt: created.addingTimeInterval(GameRules.freeSeedLifetime * 2),
            pickUpCount: 3)
    }

    /// Offsets a coordinate by meters. Good enough at city scale.
    static func offset(_ coordinate: CLLocationCoordinate2D, east: Double, north: Double) -> CLLocationCoordinate2D {
        let latDelta = north / 111_111.0
        let lonDelta = east / (111_111.0 * cos(coordinate.latitude * .pi / 180))
        return CLLocationCoordinate2D(latitude: coordinate.latitude + latDelta,
                                      longitude: coordinate.longitude + lonDelta)
    }

    /// Downtown Toronto (College Park) — the anchor when no GPS fix exists yet,
    /// matching the sound-seed test data.
    static let torontoAnchor = CLLocationCoordinate2D(latitude: 43.6626, longitude: -79.3874)
}
#endif
