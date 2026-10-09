import SwiftUI
import Photos

/// The "My Meadow" playlist cover (`Meadow/Components` → My Meadow/Playlist
/// cover): the app icon's green and its note-and-leaf mark, cropped large so
/// it reads as a cover rather than the icon. Laid out on the design's
/// 1000 pt square and scaled to `side`.
struct MyMeadowCover: View {
    var side: CGFloat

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
            Text(verbatim: MyMeadowPlaylist.name)
                .font(.system(size: 112 * unit, weight: .bold))
                .tracking(-3.36 * unit)
                .foregroundStyle(.white)
                .fixedSize()
                .offset(x: 72 * unit, y: 825 * unit)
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
    static func renderPNG() -> Data? {
        let renderer = ImageRenderer(content: MyMeadowCover(side: 1000))
        renderer.scale = 3
        return renderer.uiImage?.pngData()
    }

    @MainActor
    static func save() async -> Result {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .denied }
        guard let data = renderPNG() else { return .failed }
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
