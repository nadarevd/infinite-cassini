import SwiftUI

/// Choose how your seeds look on everyone's map. Owned skins equip on tap;
/// locked ones say how they are had. The Figma page has no picker frames, so
/// this is a plain native list built from the same `MarkerView`.
struct MarkerSkinPicker: View {
    @Environment(AppModel.self) private var model
    @State private var loadError: String?

    private var skins: [MarkerSkinDefinition] {
        // Purchasable skins are not promised while the beta sells nothing.
        MarkerSkinCatalog.bundled.skins.filter {
            model.ownedMarkerSkins.contains($0.id) || $0.availability != .purchasable || BetaMode.showsPaidFeatures
        }
    }

    private var equipped: MarkerSkin { model.me?.markerSkin ?? .matte }
    private var shape: MarkerShape { model.me?.markerShape ?? .circle }

    var body: some View {
        List {
            Section {
                Picker("Shape", selection: Binding(get: { shape }, set: { equip(equipped, $0) })) {
                    ForEach(MarkerShape.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("How your planted seeds look on everyone's map.")
            }

            if let loadError {
                Section {
                    ContentUnavailableView {
                        Label("Couldn't load your skins", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(loadError)
                    } actions: {
                        Button("Try again") { Task { await load() } }
                    }
                }
            }

            Section("Skins") {
                ForEach(skins) { skin in
                    row(skin)
                }
            }
        }
        .navigationTitle("Seed marker")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func row(_ skin: MarkerSkinDefinition) -> some View {
        let owned = model.ownedMarkerSkins.contains(skin.id)
        return Button {
            equip(skin.id, shape)
        } label: {
            HStack(spacing: 16) {
                MarkerView(skin: skin.id, shape: shape, state: MarkerState(), isSelected: false) {
                    ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                                size: MarkerGeometry.artworkRect(shape).width, cornerRadius: 0)
                }
                .padding(.vertical, 6)
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(skin.name).foregroundStyle(owned ? Meadow.ink : Meadow.inkSecondary)
                    if !owned {
                        Text(skin.howToGet).font(.footnote).foregroundStyle(Meadow.inkSecondary)
                    }
                }
                Spacer()
                if skin.id == equipped {
                    Image(systemName: "checkmark").foregroundStyle(Meadow.accent)
                } else if !owned {
                    Image(systemName: "lock.fill").foregroundStyle(Meadow.inkSecondary)
                }
            }
        }
        .disabled(!owned)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(skin.id == equipped ? .isSelected : [])
        .accessibilityHint(owned ? "" : skin.howToGet)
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
