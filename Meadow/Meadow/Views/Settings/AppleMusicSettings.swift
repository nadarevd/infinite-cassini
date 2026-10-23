import SwiftUI
import MediaPlayer

/// Settings → Apple Music in the player: one checkmark among three.
struct NowPlayingSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Section {
            ForEach(AppleMusicInPlayer.allCases) { mode in
                Button {
                    Task { await model.setAppleMusicInPlayer(mode) }
                } label: {
                    HStack {
                        Text(mode.title).foregroundStyle(Color.primary)
                        Spacer()
                        if model.appleMusicInPlayerShown == mode {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.appleMusicInPlayerShown == mode ? .isSelected : [])
            }
        } header: {
            Text("Apple Music in the player")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Puts the song you're playing in Music into Meadow's player, where you can plant it.")
                if MPMediaLibrary.authorizationStatus() == .denied {
                    // Refused once, iOS never asks again; only Settings can.
                    Link("Allow Media & Apple Music in Settings",
                         destination: URL(string: UIApplication.openSettingsURLString) ?? URL(fileURLWithPath: "/"))
                }
            }
        }
    }
}

/// Settings → Auto-plant. Three shapes: not on this account (Meadow Plus),
/// unavailable while the player setting is Off, and the switch with its
/// no-plant zone.
struct AutoPlantSettingsSection: View {
    @Environment(AppModel.self) private var model
    @State private var showZone = false

    private var playerOff: Bool { model.appleMusicInPlayerShown == .off }

    /// The first time it goes on with no Home, the zone screen opens first;
    /// nothing is planted until Home is set (`AutoPlantRule.Skip.noHome`).
    private var isOn: Binding<Bool> {
        Binding {
            model.settings.autoPlant && !playerOff
        } set: { enabled in
            Task {
                await model.setAutoPlant(enabled)
                if enabled, model.settings.autoPlant, model.settings.autoPlantHome == nil { showZone = true }
            }
        }
    }

    var body: some View {
        Section {
            if model.canAutoPlant {
                Toggle("Auto-plant what I'm playing", isOn: isOn)
                    .disabled(playerOff)
                if model.settings.autoPlant, !playerOff {
                    NavigationLink {
                        NoPlantZoneView()
                    } label: {
                        LabeledContent("No-plant zone", value: zoneSummary)
                    }
                }
                if model.settings.autoPlant, !playerOff, model.sellsPlus || model.plus != nil {
                    Toggle("Background auto-plant", isOn: background)
                }
            } else {
                LabeledContent("Auto-plant", value: "Meadow Plus")
            }
        } header: {
            Text("Auto-plant")
        } footer: {
            Text(footer)
        }
        .navigationDestination(isPresented: $showZone) { NoPlantZoneView() }
    }

    /// Meadow+. Tapping it on a free account opens its mini paywall
    /// (Figma 553:1816) instead of moving the switch.
    private var background: Binding<Bool> {
        Binding {
            model.plantsInBackground
        } set: { enabled in
            if enabled, !model.isPremium {
                model.presentMiniPaywall(.backgroundAutoPlant)
            } else {
                model.settings.backgroundAutoPlant = enabled
                if enabled { model.requestAlwaysForBackgroundAutoPlant() }
            }
        }
    }

    private var zoneSummary: String {
        guard let home = model.settings.autoPlantHome else { return "Paused until Home is set" }
        return "Home · \(DistanceText.format(home.radius))"
    }

    private var footer: String {
        if !model.canAutoPlant { return "Auto-plant is part of Meadow Plus." }
        if playerOff { return "Auto-plant needs Apple Music in the player. Choose an option above to use it." }
        let base = "Plants the song you're playing in Apple Music where you are, and tells you each time. "
        guard model.plantsInBackground else { return base + "Works only while Meadow is open or auto-collect is on." }
        guard model.location.knownAuthorization == .authorizedAlways else {
            return base + "To keep planting while Meadow is closed, set Location to Always for Meadow in Settings."
        }
        return base + "While Meadow is closed it keeps planting, and the blue location indicator shows it's on."
    }
}

/// Settings → My Meadow: the auto-add switch and the playlist cover.
struct MyMeadowSettingsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Section {
            Toggle("Add collected songs to \(MyMeadowPlaylist.name)", isOn: $model.settings.autoAddToMyMeadow)
            HStack(spacing: Meadow.Space.m) {
                MyMeadowCover(side: 44)
                    .clipShape(.rect(cornerRadius: 8))
                Text("Playlist cover")
                Spacer(minLength: Meadow.Space.s)
                Button("Save to Photos") {
                    Task { await model.saveMyMeadowCover() }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Meadow.statusSuccess)
            }
        } header: {
            Text(MyMeadowPlaylist.name)
        } footer: {
            Text("iOS doesn't let apps set playlist art. Save the cover, then in Music open \(MyMeadowPlaylist.name), "
                 + "tap Edit and choose the photo.")
        }
    }
}
