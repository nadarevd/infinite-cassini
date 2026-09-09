import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var showResetConfirm = false

    private let genreOptions = [
        "Alternative", "Hip-Hop/Rap", "R&B/Soul", "Pop", "Rock", "Electronic",
        "K-Pop", "Afrobeats", "Country", "Jazz", "Classical", "Latin", "Metal", "Folk",
    ]

    var body: some View {
        @Bindable var model = model

        Form {
            Section {
                ForEach(MusicProviderKind.allCases) { kind in
                    Button {
                        model.setProvider(kind)
                    } label: {
                        HStack {
                            Label(kind.displayName, systemImage: kind.symbolName)
                                .foregroundStyle(kind.isAvailable ? Color.primary : Color.secondary)
                            Spacer()
                            if model.settings.provider == kind {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            } else if !kind.isAvailable {
                                Text("Soon")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 8).padding(.vertical, 3)
                                    .background(Color(.tertiarySystemFill), in: Capsule())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Music provider")
            } footer: {
                Text("Seeds are provider-agnostic — switching providers never loses data. Apple Music needs a paid developer membership + subscription; the free Preview Catalog works everywhere.")
            }

            Section {
                Toggle("Auto-collect nearby seeds", isOn: $model.settings.autoCollectEnabled)
                Toggle("Notifications", isOn: $model.settings.notificationsEnabled)
                    .onChange(of: model.settings.notificationsEnabled) { _, enabled in
                        if enabled {
                            Task {
                                let granted = await NotificationService.requestPermission()
                                if !granted { model.settings.notificationsEnabled = false }
                            }
                        }
                    }
            } header: {
                Text("Gameplay")
            } footer: {
                Text("Auto-collect grabs any seed you walk within \(Int(GameRules.collectRadius))m of.")
            }

            Section {
                ForEach(model.settings.genrePriorities, id: \.self) { genre in
                    Label(genre, systemImage: "line.3.horizontal")
                }
                .onMove { from, to in
                    model.settings.genrePriorities.move(fromOffsets: from, toOffset: to)
                }
                .onDelete { offsets in
                    model.settings.genrePriorities.remove(atOffsets: offsets)
                }

                Menu {
                    ForEach(genreOptions.filter { !model.settings.genrePriorities.contains($0) }, id: \.self) { genre in
                        Button(genre) {
                            model.settings.genrePriorities.append(genre)
                        }
                    }
                } label: {
                    Label("Add genre", systemImage: "plus")
                }
            } header: {
                HStack {
                    Text("Genre priorities")
                    Spacer()
                    EditButton().font(.caption)
                }
            } footer: {
                Text("Drag to reorder. Search results and nearby filters lean toward your top genres.")
            }

            if model.auth != nil {
                Section {
                    NavigationLink {
                        AccountSettingsView()
                    } label: {
                        HStack {
                            Label("Account", systemImage: "person.crop.circle")
                            Spacer()
                            Text(model.me?.handleFormatted ?? "")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Account")
                }
            }

            Section {
                NavigationLink {
                    SubscriptionSettingsView()
                } label: {
                    HStack {
                        Label("Subscription", systemImage: "sparkles")
                        Spacer()
                        Text(model.isPremium ? "Meadow+" : "Free")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Membership")
            }

            Section {
                NavigationLink { RestrictedListView(muted: false) } label: {
                    Label("Blocked accounts", systemImage: "hand.raised")
                }
                NavigationLink { RestrictedListView(muted: true) } label: {
                    Label("Muted accounts", systemImage: "speaker.slash")
                }
                // Guideline 1.2 asks for published contact details as well as
                // the buttons — a person who cannot get a report seen has not
                // really been given a way to report anything.
                Link(destination: URL(string: "mailto:\(Meadow.supportEmail)?subject=Meadow%20safety")!) {
                    HStack {
                        Label("Contact us about safety", systemImage: "envelope")
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            } header: {
                Text("Safety")
            } footer: {
                Text("Report anything from the ••• on a post or a profile. Reported content disappears from your Meadow straight away.")
            }

            // Debug only. A release build has no backend switch — it always
            // talks to the real server — and this section used to ship
            // instructions to edit a Swift file to end users.
            #if DEBUG
            Section {
                LabeledContent("Active backend",
                               value: model.backend is MockBackend ? "Local demo world" : "Meadow server")
                Toggle("Use Meadow server", isOn: $model.settings.usesMeadowServer)
                LabeledContent("Signed in",
                               value: model.auth?.isSignedIn == true ? "Yes" : "No")
                Text("Debug builds only. Restart the app to apply.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Backend")
            }
            #endif

            #if DEBUG
            Section("Developer") {
                Button {
                    Task { await model.rescatterDemoSeeds() }
                } label: {
                    Label("Re-scatter demo seeds around me", systemImage: "sparkles")
                }
                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Reset all data", systemImage: "trash")
                }
            }
            #endif

            Section {
                LabeledContent("Version", value: "0.1.0")
                LabeledContent("Made for", value: "wandering 🌱")
            } header: {
                Text("About")
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset everything?", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("Reset all data", role: .destructive) {
                Task { await model.resetAllData() }
            }
        } message: {
            Text("Deletes your profile, seeds, collections and settings on this device.")
        }
    }
}
