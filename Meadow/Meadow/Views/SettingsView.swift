import SwiftUI

struct SettingsView: View {

    /// Read from the bundle, not typed in. It was hardcoded to "0.1.0", which
    /// stopped being true at the first release and now also disagrees with the
    /// version every analytics event carries.
    private static let version: String = {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        return build.map { "\(short) (\($0))" } ?? short
    }()
    @Environment(AppModel.self) private var model
    @State private var showResetConfirm = false
    @State private var celebration: PlusCelebration.Variant?
    #if DEBUG
    @AppStorage(OnboardingV3Flag.defaultsKey) private var onboardingV3 = OnboardingV3Flag.isOn
    @AppStorage(OnboardingV3Flag.serifKey) private var onboardingV3Serif = false
    #endif
    @State private var showTour = false
    /// The invite sheet's code while it is open. Presented here, not from the
    /// row: a sheet on a list row is ignored when the screen has its own.
    @State private var inviteCode: String?

    private let genreOptions = [
        "Alternative", "Hip-Hop/Rap", "R&B/Soul", "Pop", "Rock", "Electronic",
        "K-Pop", "Afrobeats", "Country", "Jazz", "Classical", "Latin", "Metal", "Folk",
    ]

    private var membershipLabel: String {
        switch PlusSettingsView.shape(model.plus, storeKitActive: model.subscriptions.isSubscribed) {
        case .founding: return "Founding"
        case .paid: return "Meadow+"
        case .free: return "Free"
        }
    }

    #if DEBUG
    private var simulatedPlusName: String {
        guard let simulated = model.simulatedPlus else { return "server" }
        if simulated.status == .founding { return "founding" }
        return simulated.inTrial ? "trial" : "free"
    }

    /// Opens a paywall in preview: StoreKit starts, and the gate opens until
    /// the app is relaunched.
    private func previewPaywall(_ open: () -> Void) {
        model.previewingPaywalls = true
        model.startStore()
        open()
    }
    #endif

    /// Debug screenshots of the lower sections: no scroll is reachable from
    /// a launch flag, so the first two sections step aside.
    private var opensAtLowerSections: Bool {
        #if DEBUG
        AppModel.debugScreen == "settings-bottom"
        #else
        false
        #endif
    }

    var body: some View {
        @Bindable var model = model

        Form {
            if !opensAtLowerSections {
            Section {
                // Only providers that work. A "Soon" row is a placeholder
                // feature, which App Review rejects under Guideline 2.1.
                ForEach(MusicProviderKind.allCases.filter(\.isAvailable)) { kind in
                    Button {
                        model.setProvider(kind)
                    } label: {
                        HStack {
                            Label(kind.displayName, systemImage: kind.symbolName)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            if model.settings.provider == kind {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        // `.plain` hit-tests only what is drawn, so the gap the
                        // Spacer leaves between the name and the checkmark
                        // swallowed taps: most of the row did nothing.
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Music provider")
            } footer: {
                Text("Switching never changes your seeds or your garden. Apple Music needs your own subscription.")
            }

            // Works whichever provider is picked: it reads the Music app,
            // not the catalogue Meadow searches.
            NowPlayingSettingsSection()
            }
            AutoPlantSettingsSection()

            if model.offersMyMeadow {
                MyMeadowSettingsSection()
            }

            Section {
                Toggle("Auto-collect nearby seeds", isOn: $model.settings.autoCollectEnabled)
                CollectSessionSettingsRow()
                Toggle("Notifications", isOn: $model.settings.notificationsEnabled)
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
            } header: {
                Text("Gameplay")
            } footer: {
                Text("Auto-collect grabs any seed you walk within \(Int(GameRules.collectRadius))m of. A session keeps collecting with Meadow closed, for as long as you choose, and uses more battery while on.")
            }

            NavigationBarStyleSection()

            if model.quests.board?.grantsRewards == true {
                Section {
                    Toggle("Show my rank badge", isOn: Binding(
                        get: { model.quests.board?.progress.showBadge ?? true },
                        set: { visible in
                            Task {
                                if let message = await model.quests.setBadgeVisible(visible) {
                                    model.toasts.error(message)
                                }
                            }
                        }))
                } header: {
                    Text("Quests")
                } footer: {
                    Text("Your badge sits next to your name in the feed and on your profile. "
                         + "Others see your level either way, never your progress.")
                }
            }

            // Stated plainly and switchable off, in the app rather than only
            // in a policy page. The footer names the two things people
            // actually worry about — where it goes, and whether it includes
            // location — because those are the questions a location app has
            // to answer before it is believed.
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
                InviteFriendsRow { inviteCode = $0 }
            }

            // Meadow+ has a home once the server knows your membership (every
            // beta account is founding) or once it is on sale. Before either,
            // the section says what the build is instead of offering a plan.
            if model.plus != nil || BetaMode.sellsSubscription {
                Section {
                    NavigationLink {
                        PlusSettingsView()
                    } label: {
                        HStack {
                            Label("Meadow+", systemImage: "sparkles")
                            Spacer()
                            Text(membershipLabel).foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Membership")
                }
            } else {
                Section {
                    Label("Free", systemImage: "leaf.fill")
                } header: {
                    Text("Membership")
                } footer: {
                    Text(BetaMode.freeNotice)
                }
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
            }

            // Development only (`FeatureFlags.backendSwitch`). A release build
            // has no backend switch — it always talks to the real server — and
            // does not contain this section or the Developer one (2.5.19).
            #if DEBUG
            if FeatureFlags.backendSwitch {
            Section {
                LabeledContent("Active backend",
                               value: model.backend is MockBackend ? "Local demo world" : "Meadow server")
                Toggle("Use Meadow server", isOn: $model.settings.usesMeadowServer)
                LabeledContent("Signed in",
                               value: model.auth?.isSignedIn == true ? "Yes" : "No")
                Text("Development builds only. Restart the app to apply.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Backend")
            }
            }

            if FeatureFlags.developerTools {
            Section("Developer") {
                // Read when onboarding next shows (sign out to see it).
                Toggle("Onboarding v3", isOn: $onboardingV3)
                Toggle("Onboarding v3: serif headlines", isOn: $onboardingV3Serif)
                Button {
                    OnboardingV3Flag.replay(model)
                } label: {
                    Label("Replay onboarding v3", systemImage: "play.circle")
                }
                // Paywalls before paid launch, for the people asked to look.
                // Purchases here go to the sandbox or the StoreKit file.
                Menu {
                    Button("Full paywall") { previewPaywall { model.presentPaywall(.browsing) } }
                    Button("Locked season skin") { previewPaywall { model.presentMiniPaywall(.seasonSkin(.sparkle)) } }
                    Button("Background auto-plant") { previewPaywall { model.presentMiniPaywall(.backgroundAutoPlant) } }
                    Button("Stats") { previewPaywall { model.presentMiniPaywall(.stats) } }
                    Button("Plant limit") {
                        previewPaywall {
                            model.plantLimitCard = PlantLimit(usedToday: 3, dailyLimit: 3, usedThisWeek: 7,
                                                              weeklyLimit: 10, nextFreeAt: .now.addingTimeInterval(22_320))
                        }
                    }
                } label: {
                    Label("Preview paywalls", systemImage: "creditcard")
                }
                Picker("Meadow+ as", selection: Binding(
                    get: { simulatedPlusName },
                    set: { name in
                        model.simulatedPlus = PlusMembership.simulated(name)
                        Task { await model.refreshPlus() }
                    })) {
                    Text("Server").tag("server")
                    Text("Free").tag("free")
                    Text("Trial").tag("trial")
                    Text("Founding").tag("founding")
                }
                #if DEBUG
                Menu {
                    ForEach(PlusCelebration.Variant.allCases) { variant in
                        Button(variant.title) { celebration = variant }
                    }
                } label: {
                    Label("Play Meadow+ celebration", systemImage: "rosette")
                }
                // Debug preview only: not wired to purchases yet.
                .fullScreenCover(item: $celebration) { variant in
                    PlusCelebrationView(variant: variant, profile: model.me) { celebration = nil }
                }
                #endif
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
                // On the button, so iOS 26 raises it from this row rather than
                // from the top of the Form. See `AccountSettingsView`.
                .confirmationDialog("Reset everything?", isPresented: $showResetConfirm,
                                    titleVisibility: .visible) {
                    Button("Reset all data", role: .destructive) {
                        Task { await model.resetAllData() }
                    }
                } message: {
                    Text("Deletes your profile, seeds, collections and settings on this device.")
                }
            }
            }
            #endif

            // The tour shows the whole loop without any seeds nearby, which is
            // what App Review sees from Cupertino. Onboarding was the only way
            // in, so anyone past it — a reviewer included — had lost it.
            Section {
                Button {
                    showTour = true
                } label: {
                    Label("How Meadow works", systemImage: "play.circle")
                }
            } header: {
                Text("Help")
            }

            // Terms and Privacy used to be reachable only from the paywall's
            // footer, which Guideline 3.1.2 requires there. Taking the paywall
            // out of the beta took the only in-app route to either document
            // with it, so they live here now: this is where somebody looks for
            // them, and it does not depend on a screen that may not exist.
            Section {
                Link(destination: URL(string: "\(APIConfig.webURL)/privacy")!) {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
                Link(destination: URL(string: "\(APIConfig.webURL)/terms")!) {
                    Label("Terms of Use", systemImage: "doc.text")
                }
            } header: {
                Text("Legal")
            }

            Section {
                LabeledContent("Version", value: Self.version)
                LabeledContent("Made for", value: "wandering 🌱")
            } header: {
                Text("About")
            }
        }
        .toastSlotUnderBar()
        #if DEBUG
        .navigationDestination(isPresented: .constant(AppModel.debugScreen?.hasPrefix("zone") == true)) { NoPlantZoneView() }
        // `MEADOW_SCREEN=settings-plus`: Settings › Meadow+, for screenshots.
        .navigationDestination(isPresented: .constant(AppModel.debugScreen == "settings-plus")) { PlusSettingsView() }
        .task {
            // `MEADOW_SCREEN=settings-invite`: the invite sheet, for screenshots.
            guard AppModel.debugScreen == "settings-invite" else { return }
            inviteCode = try? await model.referralCode()
        }
        #endif
        .sheet(isPresented: .init(get: { inviteCode != nil }, set: { if !$0 { inviteCode = nil } })) {
            InviteSheet(code: inviteCode ?? "")
        }
        .navigationTitle("Settings")
        .fullScreenCover(isPresented: $showTour) {
            OnboardingTourView(onFinish: { showTour = false }, onSignIn: {}, finishTitle: "Done")
        }
    }
}
