import Foundation
import UIKit

/// What somebody filled in during signup, held until there is an account to
/// write it onto.
///
/// Signing up used to hand back a session immediately, so the handle, the
/// photos and the pinned song were applied in the same breath. Requiring a
/// confirmed email broke that: sign-up now returns no session, the flow stops
/// at "check your inbox", and everything after that point never ran. The
/// visible result was somebody completing four screens of setup and arriving
/// at a profile with a placeholder avatar and a handle invented from their
/// email address.
///
/// So the answers outlive the gap. They are written here when the account is
/// created and applied on the first sign-in that finds them, which may be
/// minutes later on a different launch.
struct PendingProfileDraft: Codable, Sendable {
    var email: String
    var handle: String
    var displayName: String
    var favoriteTrack: MusicTrack?
    var provider: MusicProviderKind
    /// Optional, so drafts saved by older builds still decode.
    var attribution: SignupAttribution?
    /// Filenames, not paths. The container directory moves between installs
    /// and an absolute path recorded today can be wrong tomorrow.
    var avatarFile: String?
    var bannerFile: String?
    var savedAt: Date

    // MARK: - Storage

    private static let key = "meadow.pendingProfileDraft"

    private static func directory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
                                               in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let directory = base.appending(path: "PendingSignup", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func url(for file: String) -> URL? {
        guard let directory = try? directory() else { return nil }
        let url = directory.appending(path: file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Writes the draft, images included.
    ///
    /// The JPEGs are re-encoded here rather than carried as `UIImage`, because
    /// this has to survive the app being killed while somebody goes to find
    /// their email.
    static func save(email: String,
                     handle: String,
                     displayName: String,
                     favoriteTrack: MusicTrack?,
                     provider: MusicProviderKind,
                     attribution: SignupAttribution? = nil,
                     avatar: UIImage?,
                     banner: UIImage?) {
        do {
            let directory = try directory()
            func write(_ image: UIImage?, _ name: String) -> String? {
                guard let data = image?.jpegData(compressionQuality: 0.9) else { return nil }
                let file = "\(name)-\(UUID().uuidString).jpg"
                try? data.write(to: directory.appending(path: file), options: .atomic)
                return file
            }
            let draft = PendingProfileDraft(
                email: email,
                handle: handle,
                displayName: displayName,
                favoriteTrack: favoriteTrack,
                provider: provider,
                attribution: attribution,
                avatarFile: write(avatar, "avatar"),
                bannerFile: write(banner, "banner"),
                savedAt: .now)
            UserDefaults.standard.set(try JSONEncoder().encode(draft), forKey: key)
        } catch {
            // Losing the draft costs somebody a trip through Edit Profile. It
            // must never cost them the account, so this stays silent.
        }
    }

    /// The stored draft, if it is still worth applying.
    ///
    /// A draft older than a fortnight is discarded: whoever left it has either
    /// finished signing up by other means or is not coming back, and applying
    /// a stale handle over a profile somebody has since edited would be worse
    /// than dropping it.
    static func load() -> PendingProfileDraft? {
        guard let data = UserDefaults.standard.data(forKey: key),
              let draft = try? JSONDecoder().decode(PendingProfileDraft.self, from: data)
        else { return nil }
        guard draft.savedAt > .now.addingTimeInterval(-14 * 86_400) else {
            clear()
            return nil
        }
        return draft
    }

    static func clear() {
        if let draft = load() {
            for file in [draft.avatarFile, draft.bannerFile].compacted() {
                if let url = url(for: file) { try? FileManager.default.removeItem(at: url) }
            }
        }
        UserDefaults.standard.removeObject(forKey: key)
    }
}

private extension Sequence {
    /// `compactMap { $0 }` for a sequence of optionals, spelled once.
    func compacted<Wrapped>() -> [Wrapped] where Element == Wrapped? {
        compactMap { $0 }
    }
}
