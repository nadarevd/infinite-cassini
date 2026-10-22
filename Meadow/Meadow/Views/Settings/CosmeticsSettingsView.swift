import SwiftUI

/// Settings › Cosmetics (Figma 770:232): the nameplate and map marker, each
/// with a live mini preview that opens its picker, then the badge switches.
struct CosmeticsSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var picker: Sheet?

    enum Sheet: String, Identifiable { case nameplate, marker; var id: String { rawValue } }

    private var nameplateName: String {
        model.nameplates.definition(model.me?.nameplateID)?.name ?? "None"
    }

    private var skin: MarkerSkinDefinition {
        MarkerSkinCatalog.bundled.definition(for: model.me?.markerSkin ?? .matte)
    }

    /// "Show badges by my name" belongs to membership; the rank badge to the
    /// quest board. Either can be missing.
    private var showsPlusBadgeSwitch: Bool { model.plus != nil }
    private var showsRankSwitch: Bool { model.quests.board?.grantsRewards == true }

    var body: some View {
        List {
            Section {
                entry(title: "Nameplate", value: nameplateName, picker: .nameplate) {
                    NameplateView(nameplateID: model.me?.nameplateID, name: model.me?.displayName ?? "",
                                  subtitle: "Planted just now",
                                  avatar: AvatarView(profile: model.me, size: 31), size: .full) {
                        let me = model.me
                        let badges = UserBadges(isOfficial: me?.isOfficial ?? false, isCurator: me?.isCurator ?? false,
                                                plus: me?.plusBadge, size: 15, onDark: true, rank: me?.questBadge)
                            .owned(by: me?.id)
                        if !badges.isEmpty { badges }
                    }
                }
            }

            Section {
                entry(title: "Map marker", value: skin.name, picker: .marker) {
                    MarkerView(skin: skin.id, shape: model.me?.markerShape ?? .circle, state: MarkerState(),
                               isSelected: false) {
                        ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                                    size: skin.artworkRect(model.me?.markerShape ?? .circle).width, cornerRadius: 0)
                    }
                    .frame(width: MarkerGeometry.size.width, height: MarkerGeometry.size.height)
                    .frame(maxWidth: .infinity)
                    .frame(height: 96)
                    .background(Meadow.Pollen.mapLand, in: .rect(cornerRadius: 18, style: .continuous))
                }
            }

            if showsPlusBadgeSwitch || showsRankSwitch {
                Section {
                    if showsPlusBadgeSwitch {
                        Toggle("Show badges by my name", isOn: Binding(
                            get: { model.plus?.showBadges ?? true },
                            set: { show in Task { await model.setShowBadges(show) } }))
                    }
                    if showsRankSwitch {
                        Toggle("Show my rank badge", isOn: Binding(
                            get: { model.quests.board?.progress.showBadge ?? true },
                            set: { visible in
                                Task {
                                    if let message = await model.quests.setBadgeVisible(visible) {
                                        model.toasts.error(message)
                                    }
                                }
                            }))
                    }
                } header: {
                    Text("Badges")
                } footer: {
                    Text(showsPlusBadgeSwitch
                         ? "Turn badges off and nobody sees your Meadow+ or rank badge. You keep everything else."
                         : "Your badge sits next to your name in the feed and on your profile. Others see your level either way, never your progress.")
                }
                .tint(Meadow.settingsTile)
            }
        }
        .navigationTitle("Cosmetics")
        .navigationBarTitleDisplayMode(.inline)
        .toastSlotUnderBar()
        .sheet(item: $picker) { picker in
            switch picker {
            case .nameplate: NameplatePicker()
            case .marker: MarkerSkinPicker()
            }
        }
        #if DEBUG
        .task {
            // `MEADOW_SCREEN=settings-cosmetics-nameplate|marker` opens a picker.
            guard let screen = AppModel.debugScreen, screen.hasPrefix("settings-cosmetics-") else { return }
            try? await Task.sleep(for: .milliseconds(500))
            picker = Sheet(rawValue: String(screen.dropFirst("settings-cosmetics-".count)))
        }
        #endif
    }

    /// A card: title, current value and chevron over a live preview. One
    /// button: "Nameplate, Toronto".
    private func entry<Preview: View>(title: String, value: String, picker: Sheet,
                                      @ViewBuilder preview: () -> Preview) -> some View {
        Button { self.picker = picker } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    // Largest text: the value moves under the title.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 8) {
                            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Meadow.ink)
                                .fixedSize()
                            Spacer(minLength: 8)
                            Text(value).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Meadow.ink)
                            Text(value).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    SettingsChevron()
                }
                preview()
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(value)")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("cosmetics.\(picker.rawValue)")
    }
}
