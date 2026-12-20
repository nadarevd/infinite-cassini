import SwiftUI

// The pages behind the Settings home's rows (Figma `Meadow/Settings`).
// Each reuses the sections the one long Settings form had, regrouped.

// MARK: - Music (770:361)

/// Provider, Apple Music in the player, the My Meadow playlist and genre
/// priorities: what used to be four sections of the main form.
struct MusicSettingsView: View {
    @Environment(AppModel.self) private var model

    static let genreOptions = [
        "Alternative", "Hip-Hop/Rap", "R&B/Soul", "Pop", "Rock", "Electronic",
        "K-Pop", "Afrobeats", "Country", "Jazz", "Classical", "Latin", "Metal", "Folk",
    ]

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                // Only providers that work. A "Soon" row is a placeholder
                // feature, which App Review rejects under Guideline 2.1.
                ForEach(MusicProviderKind.allCases.filter(\.isAvailable)) { kind in
                    Button {
                        model.setProvider(kind)
                    } label: {
                        HStack {
                            Text(kind.displayName).foregroundStyle(Meadow.ink)
                            Spacer()
                            if model.settings.provider == kind {
                                Image(systemName: "checkmark")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Meadow.settingsTile)
                            }
                        }
                        // `.plain` hit-tests only what is drawn; without this
                        // the gap the Spacer leaves swallowed taps.
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.settings.provider == kind ? .isSelected : [])
                }
            } header: {
                Text("Music provider")
            } footer: {
                Text("Switching never changes your seeds or your garden. Apple Music needs your own subscription.")
            }

            // Works whichever provider is picked: it reads the Music app,
            // not the catalogue Meadow searches.
            NowPlayingSettingsSection()

            if model.offersMyMeadow {
                MyMeadowSettingsSection()
            }

            Section {
                ForEach(Array(model.settings.genrePriorities.enumerated()), id: \.element) { index, genre in
                    HStack(spacing: 16) {
                        Text("\(index + 1)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(genre)
                    }
                    .accessibilityLabel("\(index + 1), \(genre)")
                }
                .onMove { from, to in
                    model.settings.genrePriorities.move(fromOffsets: from, toOffset: to)
                }
                .onDelete { offsets in
                    model.settings.genrePriorities.remove(atOffsets: offsets)
                }

                Menu {
                    ForEach(Self.genreOptions.filter { !model.settings.genrePriorities.contains($0) }, id: \.self) { genre in
                        Button(genre) { model.settings.genrePriorities.append(genre) }
                    }
                } label: {
                    Text("Add genre").foregroundStyle(Meadow.link)
                }
            } header: {
                HStack {
                    Text("Genre priorities")
                    Spacer()
                    EditButton().font(.footnote)
                }
            } footer: {
                Text("Drag to reorder. Search results and nearby filters lean toward your top genres.")
            }
        }
        .navigationTitle("Music")
        .navigationBarTitleDisplayMode(.inline)
        .toastSlotUnderBar()
    }
}

// MARK: - Planting & collecting (771:287)

/// Auto-collect, the collect session, auto-plant, background auto-plant and
/// the no-plant zone.
struct PlantingSettingsView: View {
    @Environment(AppModel.self) private var model

    private var showsPlusHint: Bool {
        model.canAutoPlant && model.settings.autoPlant && (model.sellsPlus || model.plus != nil) && !model.isPremium
    }

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                Toggle("Auto-collect nearby seeds", isOn: $model.settings.autoCollectEnabled)
                CollectSessionSettingsRow()
            } header: {
                Text("Collecting")
            } footer: {
                Text("Auto-collect grabs any seed you walk within \(Int(GameRules.collectRadius)) m of. A session keeps collecting with Meadow closed, for as long as you choose, and uses more battery while on.")
            }

            AutoPlantSettingsSection()

            if showsPlusHint {
                Section {
                } footer: {
                    HStack(spacing: 8) {
                        MeadowPlusPill()
                        Text("Background auto-plant plants while Meadow is closed.")
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .tint(Meadow.settingsTile)
        .navigationTitle("Planting & collecting")
        .navigationBarTitleDisplayMode(.inline)
        .toastSlotUnderBar()
    }
}

// MARK: - Notifications (771:379)

/// One switch. Per-type switches need the server and come later.
struct NotificationsSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                Toggle("Allow notifications", isOn: $model.settings.notificationsEnabled)
                    .onChange(of: model.settings.notificationsEnabled) { _, enabled in
                        Task {
                            if enabled {
                                let granted = await NotificationService.requestPermission()
                                model.analytics.log(.notificationsResult,
                                                    ["granted": .bool(granted), "surface": .string("settings")])
                                if !granted { model.settings.notificationsEnabled = false }
                            }
                            // Registers, or takes this phone off the server when off.
                            await model.refreshPushRegistration()
                        }
                    }
            } footer: {
                Text("Meadow only sends what you turn on here. You can also change this in iOS Settings.")
            }
        }
        .tint(Meadow.settingsTile)
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Privacy & safety (771:420)

struct PrivacySafetySettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List {
            // Stated plainly and switchable off, in the app rather than only
            // in a policy page. The footer names where it goes and whether it
            // includes location, the questions a location app has to answer.
            Section {
                // Not "anonymous": a signed-in record carries the account id,
                // and the App Privacy label says linked. Keep the two in step.
                Toggle("Share usage data", isOn: $model.settings.analyticsEnabled)
            } header: {
                Text("Privacy")
            } footer: {
                Text("Records which features get used, so the ones nobody uses can be fixed or removed. It is linked to your account, goes only to Meadow's own server, is not used for ads, and is deleted after 180 days. It does not include your location, your notes, what you search for, or the songs you plant.")
            }

            Section {
                SettingsNavRow(title: "Blocked accounts", icon: .hand) { RestrictedListView(muted: false) }
                SettingsNavRow(title: "Muted accounts", icon: .mute) { RestrictedListView(muted: true) }
                // Guideline 1.2 asks for published contact details as well as
                // the buttons: a person who cannot get a report seen has not
                // really been given a way to report anything.
                SettingsLinkRow(title: "Contact us about safety", icon: .mail, destination: SettingsMail.safety)
            } header: {
                Text("Safety")
            } footer: {
                Text("Blocked people cannot see your seeds or profile. Muted people can, but you stop seeing theirs.")
            }
        }
        .tint(Meadow.settingsTile)
        .navigationTitle("Privacy & safety")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Appearance (772:362)

/// The navigation bar style, and whether the now playing pill takes on the
/// cover's colours. Meadow follows the iOS appearance, so there is no theme
/// choice here.
struct AppearanceSettingsView: View {
    @Environment(AppModel.self) private var model

    private var style: Binding<NavigationBarStyle> {
        Binding {
            model.settings.navigationBarStyle
        } set: { newValue in
            guard newValue != model.settings.navigationBarStyle else { return }
            withAnimation(.smooth(duration: 0.35)) {
                model.settings.navigationBarStyle = newValue
            }
        }
    }

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                Picker("Navigation bar style", selection: style) {
                    ForEach(NavigationBarStyle.allCases) { style in
                        Text(style.title).tag(style)
                    }
                }
                .pickerStyle(.navigationLink)
            } header: {
                Text("Navigation")
            } footer: {
                Text("Choose whether the plant button floats beside the tab bar or sits in the middle of it.")
            }

            Section {
                Toggle("Tinted pill", isOn: $model.settings.tintedPill)
            } header: {
                Text("Now playing")
            } footer: {
                Text("Colours the now playing pill with the album art.")
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Help & about (772:422)

struct HelpAboutSettingsView: View {
    @State private var showTour = false

    var body: some View {
        List {
            // The tour shows the whole loop without any seeds nearby, which is
            // what App Review sees from Cupertino. Onboarding was the only way
            // in, so anyone past it, a reviewer included, had lost it.
            Section {
                SettingsButtonRow(title: "How Meadow works", icon: .play) { showTour = true }
                SettingsLinkRow(title: "Contact support", icon: .mail, destination: SettingsMail.support)
            } header: {
                Text("Help")
            }

            Section {
                SettingsLinkRow(title: "Meadow on X", icon: .bubble, destination: SettingsCommunity.x)
                SettingsLinkRow(title: "Meadow on Discord", icon: .bubbles, destination: SettingsCommunity.discord)
            } header: {
                Text("Community")
            }

            Section {
                LabeledContent("Version", value: SettingsHome.version)
                LabeledContent("Made for", value: "wandering 🌱")
            } header: {
                Text("About")
            }
        }
        .navigationTitle("Help & about")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showTour) {
            OnboardingTourView(onFinish: { showTour = false }, onSignIn: {}, finishTitle: "Done")
        }
    }
}

// MARK: - Legal (772:467)

/// Terms and Privacy used to be reachable only from the paywall's footer,
/// which Guideline 3.1.2 requires there. They live here too, where somebody
/// looks for them, independent of a screen that may not exist.
struct LegalSettingsView: View {
    var body: some View {
        List {
            Section {
                SettingsLinkRow(title: "Privacy Policy", icon: .shield,
                                destination: URL(string: "\(APIConfig.webURL)/privacy")!)
                SettingsLinkRow(title: "Terms of Use", icon: .doc,
                                destination: URL(string: "\(APIConfig.webURL)/terms")!)
            } footer: {
                Text("Opens in Safari.")
            }
        }
        .navigationTitle("Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}
