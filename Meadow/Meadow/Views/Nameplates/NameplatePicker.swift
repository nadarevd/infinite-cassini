import SwiftUI

/// Choose the nameplate under your name on the seeds you plant (Figma
/// `Cosmetics / Nameplate`, 779:927). A sheet: a slice of the Now Playing
/// page wearing the nameplate in focus, then Free (Weather, Nature, Cities)
/// and To earn (Fantasy) galleries. Tapping a tile previews it; Use puts it
/// on, through `equipNameplate` (a refusal puts the old one back).
struct NameplatePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The tile in focus. Starts on what you wear.
    @State private var focus: Focus?
    @State private var lockedTaps = 0

    /// None is a choice too, so focus is "a nameplate or none".
    enum Focus: Hashable { case none, plate(String) }

    private var store: NameplateStore { model.nameplates }
    private var equipped: String? { model.me?.nameplateID }
    private var focused: Focus { focus ?? (equipped.map(Focus.plate) ?? .none) }
    private var focusedID: String? { if case .plate(let id) = focused { return id } else { return nil } }

    private var action: CosmeticAction {
        NameplatePickerLogic.action(for: store.definition(focusedID), focusedNone: focused == .none,
                                    owned: store.owned, equipped: equipped)
    }

    var body: some View {
        CosmeticPickerScaffold(
            title: "Nameplate",
            name: store.definition(focusedID)?.name ?? "None",
            status: NameplatePickerLogic.status(store.definition(focusedID), owned: store.owned),
            action: action,
            onAction: use,
            onDone: { use(); dismiss() },
            preview: { NameplatePreview(nameplateID: focusedID) },
            gallery: { gallery })
        .sensoryFeedback(.selection, trigger: focus)
        .sensoryFeedback(.impact(weight: .light), trigger: lockedTaps)
        .task { await store.load() }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
              count: CosmeticGrid.columnCount(typeSize))
    }

    /// One column at the largest sizes: the art runs full width as a plate.
    private var artAspect: CGFloat { CosmeticGrid.columnCount(typeSize) == 1 ? 3 : 1 }

    @ViewBuilder private var gallery: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(NameplatePickerLogic.galleries(store.catalog)) { gallery in
                CosmeticGalleryHeading(title: gallery.title, isGroup: true)
                ForEach(gallery.sections) { section in
                    CosmeticGalleryHeading(title: NameplatePickerLogic.title(section.group), isGroup: false)
                    LazyVGrid(columns: columns, spacing: 10) {
                        if section.group == NameplatePickerLogic.groupOrder.first { noneTile }
                        ForEach(section.items) { tile($0) }
                    }
                }
            }
        }
    }

    private var noneTile: some View {
        CosmeticTile(name: "None", isSelected: focused == .none, isWearing: equipped == nil, lock: nil,
                     artAspect: artAspect, action: { focus = Focus.none }) {
            Image(systemName: "circle.slash")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(.secondary)
        }
    }

    private func tile(_ item: NameplateDefinition) -> some View {
        let state = NameplatePickerLogic.state(item, owned: store.owned, equipped: equipped)
        return CosmeticTile(name: item.name, isSelected: focused == .plate(item.id),
                            isWearing: state == .equipped, lock: state == .locked ? .locked : nil,
                            hint: item.earnHint, artAspect: artAspect,
                            action: {
                                if state == .locked { lockedTaps += 1 }
                                focus = .plate(item.id)
                            }) {
            NameplateTileArt(nameplateID: item.id)
        }
    }

    private func use() {
        guard action == .use else { return }
        let id = focusedID
        Task { await model.equipNameplate(id) }
    }
}

/// A nameplate's art filling a square tile, its landmark centred (Figma
/// 786:5427: the plate drawn at 2.26x, scrolled to the art's subject).
struct NameplateTileArt: View {
    var nameplateID: String
    @Environment(NameplateStore.self) private var store: NameplateStore?

    private var renderer: NameplateRenderer? {
        (store ?? NameplateStore.current)?.renderer(for: nameplateID)
            ?? NameplateLibrary.bundled.renderer(for: nameplateID)
    }

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            Self.draw(renderer, id: nameplateID, in: &context, size: size)
        }
        .accessibilityHidden(true)
    }

    static func draw(_ renderer: NameplateRenderer?, id: String, in context: inout GraphicsContext, size: CGSize) {
        let base = renderer?.base ?? NameplateLibrary.plainBase
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
        guard let renderer else { return }
        // The art box is 200 x 56 art units; Figma draws it 126.5 pt tall in
        // a 110 pt tile, 8 pt above the top.
        let unit = size.height / 110
        let scale = 2.259 * unit
        context.translateBy(x: size.width / 2 - focalX(id) * scale, y: -8 * unit)
        context.scaleBy(x: scale, y: scale)
        renderer.draw(in: &context, time: NameplateCanvas.stillTime)
    }

    /// Where each plate's subject sits across its art box, read off Figma's
    /// tiles. Unknown plates centre on the art's middle-right.
    static func focalX(_ id: String) -> CGFloat {
        focal[id] ?? 150
    }

    static let focal: [String: CGFloat] = [
        "golden": 164, "sunset": 150, "snowfall": 165, "thunderstorm": 140, "aurora": 140,
        "nightstars": 166, "fog": 140, "clouds": 168, "rain": 146, "meadow": 140,
        "toronto": 150, "montreal": 152, "vancouver": 137, "chicago": 138, "newyork": 134,
        "boston": 140, "baltimore": 90, "washingtondc": 149, "miami": 112, "seattle": 150,
        "sanfrancisco": 102, "losangeles": 150, "sakura": 158, "ember": 130, "starfield": 160,
    ]
}

/// The sticky preview: a slice of the Now Playing page with your planter row
/// wearing the nameplate in focus (Figma 802:41255). At the accessibility
/// sizes it is the planter row alone, so the gallery keeps the room.
struct NameplatePreview: View {
    var nameplateID: String?
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize

    private var song: (title: String, artist: String, artwork: URL?) {
        if let track = model.me?.favoriteTrack { return (track.title, track.artistName, track.artworkURL) }
        return ("Low Tide Static", "The Quiet Harbours", nil)
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            plate
                .padding(14)
                .frame(maxWidth: .infinity)
                .background(wash)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                VStack(spacing: 4) {
                    Text(song.title).font(.title3.bold()).foregroundStyle(.white)
                    Text(song.artist).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                chips
                plate
                Label("Trinity Bellwoods Park, Toronto", systemImage: "mappin")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                Text("Comments (5)").font(.headline).foregroundStyle(.white)
                skeletonNote
            }
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 300, alignment: .top)
            .clipped()
            .background(wash)
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, Color.black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 40)
            }
        }
    }

    private var plate: some View {
        NameplateView(nameplateID: nameplateID, name: model.me?.displayName ?? "",
                      subtitle: "Planted just now",
                      avatar: AvatarView(profile: model.me, size: 31), size: .full) {
            let me = model.me
            let badges = UserBadges(isOfficial: me?.isOfficial ?? false, isCurator: me?.isCurator ?? false,
                                    plus: me?.plusBadge, size: 15, onDark: true, rank: me?.questBadge)
                .owned(by: me?.id)
            if !badges.isEmpty { badges }
        }
        .animation(.easeInOut(duration: 0.2), value: nameplateID)
    }

    private var chips: some View {
        HStack(spacing: 3) {
            PlayerChip(icon: Image("cards-heart-outline"), text: "24", horizontalInset: 14)
            PlayerChip(icon: Image(systemName: "apple.logo"), text: nil, fill: PlayerChip.appleMusicFill)
            PlayerChip(icon: Image("information"), text: nil)
            Spacer(minLength: 8)
            PlayerStat(icon: Image("account-arrow-up"), text: "19", accessibilityText: "19 pickups")
            PlayerStat(icon: Image("comment-text"), text: "5", accessibilityText: "5 comments")
            PlayerStat(icon: Image("location-arrow"), text: "34 m", accessibilityText: "34 metres", iconInset: 2)
        }
        .lineLimit(1)
    }

    /// A faded comment: shapes, not words, so the plate stays the subject.
    private var skeletonNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(.white.opacity(0.25)).frame(width: 31, height: 31)
            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(.white.opacity(0.25)).frame(width: 110, height: 8)
                Capsule().fill(.white.opacity(0.18)).frame(height: 10)
            }
        }
    }

    /// The cover's colours, blurred and dimmed, as the player paints them.
    private var wash: some View {
        ZStack {
            Theme.artworkFallback
            if let artwork = song.artwork {
                ArtworkView(url: artwork, size: 300, cornerRadius: 0)
                    .scaleEffect(2.2)
                    .blur(radius: 40)
            }
            Color.black.opacity(0.35)
        }
        .clipped()
    }
}
