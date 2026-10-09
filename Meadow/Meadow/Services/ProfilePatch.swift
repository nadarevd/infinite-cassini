import Foundation

/// The columns `updateProfile` may write (009's and 022's column grants).
/// Typed, so the body no longer goes through `JSONSerialization`. Every
/// optional is written as an explicit null: leaving a key out would keep
/// the old value, and clearing a website or a song must clear it.
struct ProfilePatch: Encodable {
    var handle: String
    var displayName: String
    var bio: String
    var avatarURL: String?
    var bannerURL: String?
    var website: String?
    var location: String?
    var markerSkin: String
    var favoriteTrack: MusicTrack?

    init(_ profile: UserProfile) {
        handle = profile.handle
        displayName = profile.displayName
        bio = profile.bio
        avatarURL = Self.remote(profile.avatarURL)
        bannerURL = Self.remote(profile.bannerURL)
        website = profile.website?.absoluteString
        location = profile.location.flatMap(ProfileLinks.location)
        markerSkin = profile.markerSkin.rawValue
        favoriteTrack = profile.favoriteTrack?.storable
    }

    /// Only remote URLs are written: a file URL is a photo still in this
    /// app's container, which means nothing to another device.
    static func remote(_ url: URL?) -> String? {
        guard let url, !url.isFileURL else { return nil }
        return url.absoluteString
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(handle, forKey: .handle)
        try container.encode(displayName, forKey: .displayName)
        try container.encode(bio, forKey: .bio)
        try container.encode(avatarURL, forKey: .avatarURL)
        try container.encode(bannerURL, forKey: .bannerURL)
        try container.encode(website, forKey: .website)
        try container.encode(location, forKey: .location)
        try container.encode(markerSkin, forKey: .markerSkin)
        try container.encode(favoriteTrack, forKey: .favoriteTrack)
    }

    private enum CodingKeys: String, CodingKey {
        case handle, bio, website, location
        case displayName = "display_name", avatarURL = "avatar_url", bannerURL = "banner_url"
        case markerSkin = "marker_skin", favoriteTrack = "favorite_track"
    }
}
