import SwiftUI
import Photos

/// The "My Meadow" playlist cover (`Meadow/Components` → My Meadow/Playlist
/// cover): the app icon's green and its note-and-leaf mark, cropped large so
/// it reads as a cover rather than the icon. Laid out on the design's
/// 1000 pt square and scaled to `side`.
struct MyMeadowCover: View {
    var side: CGFloat
    /// The playlist's name, set on the cover so a saved picture matches the
    /// playlist it is for (a garden export uses its own name).
    var title: String = MyMeadowPlaylist.name

    /// The icon's three greens, top to bottom.
    static let gradient = LinearGradient(
        stops: [.init(color: Color(red: 0.376, green: 0.902, blue: 0.522), location: 0),
                .init(color: Color(red: 0.231, green: 0.776, blue: 0.392), location: 0.5),
                .init(color: Color(red: 0.094, green: 0.663, blue: 0.275), location: 1)],
        startPoint: .top, endPoint: .bottom)

    var body: some View {
        let unit = side / 1000
        ZStack(alignment: .topLeading) {
            Self.gradient
            Image("MeadowGlyph")
                .resizable()
                .renderingMode(.template)
                .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.82)],
                                                startPoint: .top, endPoint: .bottom))
                .frame(width: 656 * unit, height: 820 * unit)
                .shadow(color: Color(red: 0, green: 0.251, blue: 0.078).opacity(0.22),
                        radius: 340 * unit, y: 492 * unit)
                .offset(x: 374 * unit, y: -40 * unit)
            // One line, bottom-anchored where the design's line sits (y 825),
            // below the glyph (which ends at y 780). A longer export name
            // shrinks to fit rather than wrapping up into the note.
            Text(verbatim: title)
                .font(.system(size: 112 * unit, weight: .bold))
                .tracking(-3.36 * unit)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .frame(width: 856 * unit, height: 1000 * unit - 41 * unit, alignment: .bottomLeading)
                .offset(x: 72 * unit)
        }
        .frame(width: side, height: side)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Saves the cover to Photos with add-only access, the least Photos can
/// grant: Meadow can put the picture in but never read the library.
enum MyMeadowCoverSaver {
    enum Result: Equatable { case saved, denied, failed }

    /// 1000 pt at 3x: the 3000 px square the design exports.
    @MainActor
    static func renderPNG(title: String = MyMeadowPlaylist.name) -> Data? {
        let renderer = ImageRenderer(content: MyMeadowCover(side: 1000, title: title))
        renderer.scale = 3
        return renderer.uiImage?.pngData()
    }

    @MainActor
    static func save(title: String = MyMeadowPlaylist.name) async -> Result {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        guard let data = renderPNG(title: title) else { return .failed }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}

/// One "Add the Meadow cover" offer: which playlist, and the name to set on
/// its cover.
struct CoverOffer: Identifiable, Equatable {
    /// Stable per playlist: the library ID when known, else the name.
    var playlistKey: String
    var title: String
    var id: String { playlistKey }
}

/// Remembers which playlists were already offered a cover, so the card shows
/// once per playlist and never nags.
struct CoverOfferLedger {
    var defaults: UserDefaults = .standard
    static let prefix = "meadow.coverOffered."
    /// 0.3.0's single flag for My Meadow, still honoured.
    static let legacyMyMeadowKey = "meadow.myMeadow.coverOffered"

    func hasOffered(_ playlistKey: String, isMyMeadow: Bool = false) -> Bool {
        defaults.bool(forKey: Self.prefix + playlistKey)
            || (isMyMeadow && defaults.bool(forKey: Self.legacyMyMeadowKey))
    }

    /// True the first time for a playlist (and records it), false after.
    mutating func claim(_ playlistKey: String, isMyMeadow: Bool = false) -> Bool {
        guard !hasOffered(playlistKey, isMyMeadow: isMyMeadow) else { return false }
        defaults.set(true, forKey: Self.prefix + playlistKey)
        if isMyMeadow { defaults.set(true, forKey: Self.legacyMyMeadowKey) }
        return true
    }
}

/// The "Add the Meadow cover" card: iOS gives apps no way to set playlist
/// art, so this saves the cover to Photos and says where to put it.
struct CoverOfferCard: View {
    var title: String
    var save: () -> Void
    var dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.m) {
            HStack(alignment: .top, spacing: Meadow.Space.m) {
                MyMeadowCover(side: 64, title: title)
                    .clipShape(.rect(cornerRadius: 10))
                VStack(alignment: .leading, spacing: Meadow.Space.xs) {
                    Text("Add the Meadow cover")
                        .font(.headline)
                    Text("In Music, open the playlist, tap Edit, then choose the photo.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button("Not now", systemImage: "xmark", action: dismiss)
                    .labelStyle(.iconOnly)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 44, minHeight: 44, alignment: .topTrailing)
                    .buttonStyle(.plain)
            }
            Button(action: save) {
                Label("Save cover to Photos", systemImage: "photo.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Meadow.statusSuccess)
        }
        .padding(Meadow.Space.l)
    }
}
