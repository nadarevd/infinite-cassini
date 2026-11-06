import SwiftUI

/// Choose how your seeds look on everyone's map (Figma `Cosmetics / Map
/// marker`, 779:2754). A sheet: your marker among faded neighbours on the
/// map, the shape, then Yours, To earn, Meadow+ and Limited edition. Tapping
/// a tile previews it and plays its animation once; Use puts it on.
struct MarkerSkinPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale
    @State private var loadError: String?
    @State private var focus: MarkerSkin?
    @State private var shapeChoice: MarkerShape?
    /// Bumped per skin on focus, so its tile plays the animation once.
    @State private var replays: [MarkerSkin: Int] = [:]
    @State private var lockedTaps = 0

    private var equipped: MarkerSkin { model.me?.markerSkin ?? .matte }
    private var equippedShape: MarkerShape { model.me?.markerShape ?? .circle }
    private var focused: MarkerSkin { focus ?? equipped }
    private var shape: MarkerShape { shapeChoice ?? equippedShape }
    private var definition: MarkerSkinDefinition { MarkerSkinCatalog.bundled.definition(for: focused) }

    private var action: CosmeticAction {
        MarkerSkinPickerLogic.action(for: definition, shape: shape, owned: model.ownedMarkerSkins,
                                     equipped: equipped, equippedShape: equippedShape,
                                     sellsPlus: model.sellsPlus)
    }

    var body: some View {
        CosmeticPickerScaffold(
            title: "Map marker",
            name: definition.name,
            status: MarkerSkinPickerLogic.status(definition, owned: model.ownedMarkerSkins),
            action: action,
            onAction: act,
            onDone: { if action == .use { act() }; dismiss() },
            preview: { MarkerMapPreview(skin: focused, shape: shape, replay: replays[focused, default: 0]) },
            gallery: { gallery })
        .sensoryFeedback(.selection, trigger: focus)
        .sensoryFeedback(.impact(weight: .light), trigger: lockedTaps)
        .task { await load() }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top),
              count: CosmeticGrid.columnCount(typeSize))
    }

    @ViewBuilder private var gallery: some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("Shape", selection: Binding(get: { shape }, set: { shapeChoice = $0 })) {
                ForEach(MarkerShape.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)

            if let loadError {
                ContentUnavailableView {
                    Label("Couldn't load your skins", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("Try again") { Task { await load() } }
                }
            }

            ForEach(MarkerSkinPickerLogic.sections(MarkerSkinCatalog.bundled.skins, owned: model.ownedMarkerSkins,
                                                   showsPurchasable: model.showsPaidFeatures)) { section in
                CosmeticGalleryHeading(title: section.kind.title, isGroup: true)
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(section.skins) { tile($0, kind: section.kind) }
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: shape)
    }

    private func tile(_ skin: MarkerSkinDefinition, kind: MarkerSkinPickerLogic.Kind) -> some View {
        let owned = model.ownedMarkerSkins.contains(skin.id)
        let lock: CosmeticLock? = owned ? nil : (skin.availability == .purchasable ? .plus : .locked)
        return CosmeticTile(name: skin.name, isSelected: skin.id == focused, isWearing: skin.id == equipped,
                            lock: lock, hint: skin.howToGet,
                            action: {
                                if !owned { lockedTaps += 1 }
                                focus = skin.id
                                replays[skin.id, default: 0] += 1
                            }) {
            markerArt(skin)
        }
    }

    /// The skin at 1.55x, centred in its tile with room for Eldertree's canopy.
    private func markerArt(_ skin: MarkerSkinDefinition) -> some View {
        let scale: CGFloat = 1.55
        return MarkerView(skin: skin.id, shape: shape, state: MarkerState(), isSelected: false,
                          replay: replays[skin.id, default: 0]) {
            ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                        size: skin.artworkRect(shape).width, cornerRadius: 0)
        }
        // Chassis bitmaps render at the preview's real size, not 1x blown up.
        .environment(\.displayScale, displayScale * scale)
        .scaleEffect(scale)
        .frame(width: MarkerGeometry.size.width * scale, height: MarkerGeometry.size.height * scale)
        .padding(.top, 6)
    }

    private func act() {
        switch action {
        case .use:
            let skin = focused, shape = shape
            Task { await model.equipMarkerSkin(skin, shape: shape) }
        case .seePlus:
            model.presentMiniPaywall(.seasonSkin(focused))
        case .wearing, .locked:
            break
        }
    }

    private func load() async {
        do {
            try await model.refreshOwnedMarkerSkins()
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }
}

/// Your marker on a slice of the Explore map among faded neighbours (Figma
/// 787:9877). Shorter at the accessibility sizes, so the gallery keeps room.
struct MarkerMapPreview: View {
    var skin: MarkerSkin
    var shape: MarkerShape
    var replay: Int
    @Environment(AppModel.self) private var model
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Neighbours in Figma's 370 x 220 frame: top-left corner, skin, cover.
    private static let neighbours: [(CGPoint, MarkerSkin, String)] = [
        (CGPoint(x: 40, y: 30), .matte, "TourArtSOS"),
        (CGPoint(x: 300, y: 120), .glossy, "TourArtIceman"),
        (CGPoint(x: 60, y: 130), .matte, "TourArtNightjob"),
        (CGPoint(x: 230, y: 24), .glossy, "TourArtLoveMaze"),
        (CGPoint(x: 320, y: 40), .matte, "TourArtPinkWhite"),
    ]

    var body: some View {
        let height: CGFloat = typeSize.isAccessibilitySize ? 150 : 190
        GeometryReader { proxy in
            let kx = proxy.size.width / 370
            let ky = height / 220
            ZStack(alignment: .topLeading) {
                Image("MarkerPreviewMap")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: height)
                    .clipped()
                ForEach(Array(Self.neighbours.enumerated()), id: \.offset) { _, neighbour in
                    marker(neighbour.1, scale: 0.75, replay: 0) {
                        Image(neighbour.2).resizable().scaledToFill()
                    }
                    .opacity(0.35)
                    .offset(x: neighbour.0.x * kx, y: neighbour.0.y * ky)
                }
                marker(skin, scale: 1.6, replay: replay) {
                    ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                                size: skin.definition.artworkRect(shape).width, cornerRadius: 0)
                }
                .offset(x: proxy.size.width / 2 - 38.4, y: (49.2 + 52.8) * ky - 52.8)
            }
        }
        .frame(height: height)
        .background(Color(red: 0.114, green: 0.118, blue: 0.129))
    }

    private func marker<Art: View>(_ skin: MarkerSkin, scale: CGFloat, replay: Int,
                                   @ViewBuilder art: @escaping () -> Art) -> some View {
        MarkerView(skin: skin, shape: shape, state: MarkerState(), isSelected: false, replay: replay, artwork: art)
            .environment(\.displayScale, displayScale * scale)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: MarkerGeometry.size.width * scale, height: MarkerGeometry.size.height * scale,
                   alignment: .topLeading)
    }
}

/// The picker's galleries and button, apart from the view so they can be tested.
enum MarkerSkinPickerLogic {
    enum Kind: String, CaseIterable, Equatable {
        case yours, earn, plus, edition

        var title: String {
            switch self {
            case .yours: "Yours"
            case .earn: "To earn"
            case .plus: "Meadow+"
            case .edition: "Limited edition"
            }
        }
    }

    struct Section: Identifiable, Equatable {
        var kind: Kind
        var skins: [MarkerSkinDefinition]
        var id: Kind { kind }
    }

    /// Owned skins under Yours, the rest by how they are had. Meadow+ skins
    /// are not promised while the beta sells nothing. Catalogue order within.
    static func sections(_ skins: [MarkerSkinDefinition], owned: Set<MarkerSkin>,
                         showsPurchasable: Bool) -> [Section] {
        func kind(_ skin: MarkerSkinDefinition) -> Kind? {
            if owned.contains(skin.id) { return .yours }
            switch skin.availability {
            case .free: return .yours
            case .earned: return .earn
            case .purchasable: return showsPurchasable ? .plus : nil
            case .edition: return .edition
            }
        }
        // The shared order: owned first, then locked by rarity, and no
        // Meadow+ skin promised while the beta sells nothing.
        let ordered = MarkerSkinOrder.sorted(skins, owned: owned, equipped: .matte, showsPurchasable: showsPurchasable)
        return Kind.allCases.compactMap { k in
            let items = ordered.filter { kind($0) == k }
            return items.isEmpty ? nil : Section(kind: k, skins: items)
        }
    }

    static func rarityName(_ rarity: MarkerSkinDefinition.Rarity) -> String {
        switch rarity {
        case .common: "Common"
        case .rare: "Rare"
        case .epic: "Epic"
        case .legendary: "Legendary"
        case .edition: "Limited edition"
        }
    }

    /// "Epic · Yours", or the rarity and how a locked one is had.
    static func status(_ skin: MarkerSkinDefinition, owned: Set<MarkerSkin>) -> String {
        let rarity = rarityName(skin.rarity)
        if owned.contains(skin.id) { return "\(rarity) · Yours" }
        return skin.howToGet.isEmpty ? rarity : "\(rarity) · \(skin.howToGet)"
    }

    /// What the Use button does. A locked Meadow+ skin opens the paywall
    /// only while Meadow+ is on sale; otherwise it is simply locked.
    static func action(for skin: MarkerSkinDefinition, shape: MarkerShape, owned: Set<MarkerSkin>,
                       equipped: MarkerSkin, equippedShape: MarkerShape, sellsPlus: Bool) -> CosmeticAction {
        if skin.id == equipped && shape == equippedShape { return .wearing }
        if owned.contains(skin.id) || skin.id == equipped { return .use }
        if skin.availability == .purchasable && sellsPlus { return .seePlus }
        return .locked
    }
}

/// The picker's order: owned, then locked by rarity (rarest last). Equipping
/// never moves a tile, so the grid stays put under your finger. Purchasable skins are not promised while the beta sells nothing.
enum MarkerSkinOrder {
    static func sorted(_ skins: [MarkerSkinDefinition], owned: Set<MarkerSkin>, equipped: MarkerSkin,
                       showsPurchasable: Bool) -> [MarkerSkinDefinition] {
        let shown = skins.filter { owned.contains($0.id) || $0.availability != .purchasable || showsPurchasable }
        let rank: (MarkerSkinDefinition) -> (Int, Int) = { skin in
            if owned.contains(skin.id) { return (1, 0) }
            return (2, MarkerSkinDefinition.Rarity.allCases.firstIndex(of: skin.rarity) ?? 0)
        }
        // Stable: equal ranks keep the catalogue's order.
        return shown.enumerated().sorted { lhs, rhs in
            let left = rank(lhs.element), right = rank(rhs.element)
            return left != right ? left < right : lhs.offset < rhs.offset
        }.map(\.element)
    }
}
