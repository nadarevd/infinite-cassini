import SwiftUI

/// Choose how your seeds look on everyone's map (Figma `Meadow/Markers` · 11).
/// A grid of previews: owned skins equip on tap and play their select
/// animation once; locked ones say how they are had and answer with a light tap.
struct MarkerSkinPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.displayScale) private var displayScale
    @State private var loadError: String?
    /// Bumped per skin on equip, so that preview plays its animation once.
    @State private var replays: [MarkerSkin: Int] = [:]
    @State private var lockedTaps = 0

    private var equipped: MarkerSkin { model.me?.markerSkin ?? .matte }
    private var shape: MarkerShape { model.me?.markerShape ?? .circle }

    private var skins: [MarkerSkinDefinition] {
        MarkerSkinOrder.sorted(MarkerSkinCatalog.bundled.skins, owned: model.ownedMarkerSkins,
                               equipped: equipped, showsPurchasable: model.showsPaidFeatures)
    }

    /// One column from AX1 up, so names and how-to-get lines never truncate.
    private var columns: [GridItem] {
        let column = GridItem(.flexible(), spacing: 12, alignment: .top)
        return Array(repeating: column, count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Shape", selection: Binding(get: { shape }, set: { equip(equipped, $0) })) {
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

                LazyVGrid(columns: columns, spacing: 22) {
                    ForEach(skins) { tile($0) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .animation(.easeInOut(duration: 0.2), value: shape)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Seed marker")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: equipped)
        .sensoryFeedback(.impact(weight: .light), trigger: lockedTaps)
        .task { await load() }
    }

    private func tile(_ skin: MarkerSkinDefinition) -> some View {
        let owned = model.ownedMarkerSkins.contains(skin.id)
        let isEquipped = skin.id == equipped
        return Button {
            if owned {
                equip(skin.id, shape)
                replays[skin.id, default: 0] += 1
            } else {
                lockedTaps += 1
                // A Meadow+ skin answers with its mini paywall (after launch).
                if skin.availability == .purchasable { model.presentMiniPaywall(.seasonSkin(skin.id)) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                preview(skin, equipped: isEquipped).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(skin.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(owned ? Meadow.ink : Meadow.inkSecondary)
                    status(skin, owned: owned, equipped: isEquipped)
                        .font(.footnote)
                }
                .padding(.horizontal, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(owned ? skin.name : "\(skin.name), locked, \(skin.howToGet)")
        .accessibilityAddTraits(isEquipped ? .isSelected : [])
    }

    /// The skin at 2× (2.6× at AX sizes) on its tile, ringed and checked when equipped.
    private func preview(_ skin: MarkerSkinDefinition, equipped isEquipped: Bool) -> some View {
        let scale: CGFloat = typeSize.isAccessibilitySize ? 2.6 : 2
        return MarkerView(skin: skin.id, shape: shape, state: MarkerState(), isSelected: false,
                          replay: replays[skin.id, default: 0]) {
            ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                        size: skin.artworkRect(shape).width, cornerRadius: 0)
        }
        // Chassis bitmaps render at the preview's real size, not 1× blown up.
        .environment(\.displayScale, displayScale * scale)
        .scaleEffect(scale)
        .frame(width: MarkerGeometry.size.width * scale, height: MarkerGeometry.size.height * scale)
        // Room above for Eldertree's canopy, which reaches past the body.
        .padding(.top, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(isEquipped ? Meadow.accent.opacity(0.14) : Color(.secondarySystemGroupedBackground),
                    in: .rect(cornerRadius: 22))
        .scaleEffect(isEquipped ? 1 : 0.97)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isEquipped)
        .overlay {
            if isEquipped {
                RoundedRectangle(cornerRadius: 22).strokeBorder(Meadow.accent, lineWidth: 3.5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isEquipped {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .transition(.scale.combined(with: .opacity))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Meadow.accent)
                    .padding(8)
            }
        }
    }

    @ViewBuilder private func status(_ skin: MarkerSkinDefinition, owned: Bool, equipped: Bool) -> some View {
        if !owned && !equipped {
            Label(skin.howToGet, systemImage: "lock.fill")
                .labelStyle(.titleAndIcon)
                .foregroundStyle(Meadow.inkSecondary)
        }
    }

    private func equip(_ skin: MarkerSkin, _ shape: MarkerShape) {
        Task { await model.equipMarkerSkin(skin, shape: shape) }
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
