import SwiftUI

/// One entry on the Settings home (Figma `Meadow/Settings`, 769:39022).
enum SettingsItem: String, CaseIterable, Hashable, Identifiable {
    case plus, music, planting, notifications
    case account, profile, cosmetics, privacy
    case appearance
    case invite, help, legal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .plus: "Meadow+"
        case .music: "Music"
        case .planting: "Planting & collecting"
        case .notifications: "Notifications"
        case .account: "Account"
        case .profile: "Profile"
        case .cosmetics: "Cosmetics"
        case .privacy: "Privacy & safety"
        case .appearance: "Appearance"
        case .invite: "Invite friends"
        case .help: "Help & about"
        case .legal: "Legal"
        }
    }

    var icon: SettingsIcon {
        switch self {
        case .plus: .sparkles
        case .music: .music
        case .planting: .sprout
        case .notifications: .bell
        case .account: .person
        case .profile: .pencil
        case .cosmetics: .palette
        case .privacy: .shield
        case .appearance: .appearance
        case .invite: .gift
        case .help: .help
        case .legal: .doc
        }
    }
}

/// The Settings home's groups, in order. Apart from the view so the
/// structure can be tested.
enum SettingsHome {
    struct Group: Identifiable, Equatable {
        /// Nil for the Meadow+ card, which has no header.
        var title: String?
        var items: [SettingsItem]
        var id: String { title ?? "top" }
    }

    static let groups: [Group] = [
        Group(title: nil, items: [.plus]),
        Group(title: "Play", items: [.music, .planting, .notifications]),
        Group(title: "You", items: [.account, .profile, .cosmetics, .privacy]),
        Group(title: "Display", items: [.appearance]),
        Group(title: "Meadow", items: [.invite, .help, .legal]),
    ]

    /// "1.0.0 (42)", read from the bundle.
    static let version: String = {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        return build.map { "\(short) (\($0))" } ?? short
    }()
}

/// Settings: a profile card, then ten rows in four labelled groups, each
/// pushing a short page (Figma 769:39022, notes 782:3165).
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showEditProfile = false
    /// The invite sheet's code while it is open. Presented here, not from the
    /// row: a sheet on a list row is ignored when the screen has its own.
    @State private var inviteCode: String?
    #if DEBUG
    @State private var debugPage: SettingsItem?
    @State private var showResetConfirm = false
    @State private var celebration: PlusCelebration.Variant?
    @AppStorage(OnboardingV3Flag.defaultsKey) private var onboardingV3 = OnboardingV3Flag.isOn
    @AppStorage(OnboardingV3Flag.serifKey) private var onboardingV3Serif = false
    #endif

    private var membershipLabel: String {
        switch PlusSettingsView.shape(model.plus, storeKitActive: model.subscriptions.isSubscribed) {
        case .founding: return "Founding"
        case .paid:
            let plan = (model.plus?.productID ?? model.subscriptions.activePlan?.rawValue)
                .flatMap(SubscriptionStore.Plan.init(rawValue:))?.title
            return plan ?? "Meadow+"
        case .free: return "Free"
        }
    }

    /// Meadow+ has a page once the server knows your membership (every beta
    /// account is founding) or once it is on sale. Before either, the row
    /// says what the build is instead of offering a plan.
    private var plusHasPage: Bool { model.plus != nil || BetaMode.sellsSubscription }

    var body: some View {
        List {
            if let me = model.me {
                Section { profileCard(me) }
            }

            ForEach(SettingsHome.groups) { group in
                let items = group.items.filter(isShown)
                if !items.isEmpty {
                    Section {
                        ForEach(items) { row($0) }
                    } header: {
                        if let title = group.title {
                            Text(title).accessibilityAddTraits(.isHeader)
                        }
                    } footer: {
                        if group.items == [.plus], !plusHasPage {
                            Text(BetaMode.freeNotice)
                        }
                    }
                }
            }

            #if DEBUG
            developerSections
            #endif

            Section {
            } footer: {
                Text("Meadow \(SettingsHome.version)")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Version \(SettingsHome.version)")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.hidden, for: .tabBar)
        .toastSlotUnderBar()
        .sheet(isPresented: $showEditProfile) { EditProfileSheet() }
        .sheet(isPresented: .init(get: { inviteCode != nil }, set: { if !$0 { inviteCode = nil } })) {
            InviteSheet(code: inviteCode ?? "")
        }
        #if DEBUG
        .task { await openDebugScreen() }
        .navigationDestination(item: $debugPage) { page(for: $0) }
        .navigationDestination(isPresented: .constant(AppModel.debugScreen?.hasPrefix("zone") == true)) { NoPlantZoneView() }
        #endif
    }

    private func isShown(_ item: SettingsItem) -> Bool {
        switch item {
        case .account: model.auth != nil
        case .profile: model.me != nil
        default: true
        }
    }

    // MARK: - Profile card

    /// "Maya Chen, at mayagrows, Edit profile, button": one tap from Settings
    /// to your profile, as in iOS Settings.
    private func profileCard(_ me: UserProfile) -> some View {
        Button { showEditProfile = true } label: {
            HStack(spacing: 14) {
                AvatarView(profile: me, size: typeSize.isAccessibilitySize ? 44 : 60)
                VStack(alignment: .leading, spacing: 2) {
                    Text(me.displayName)
                        .font(.title3.bold())
                        .foregroundStyle(Meadow.ink)
                    Text(me.handleFormatted)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Edit profile")
                        .font(.subheadline)
                        .foregroundStyle(Meadow.link)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                SettingsChevron()
            }
            .padding(.vertical, 4)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(me.displayName), at \(me.handle), Edit profile")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("settings.profileCard")
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(_ item: SettingsItem) -> some View {
        switch item {
        case .plus:
            if plusHasPage {
                SettingsNavRow(title: item.title, icon: item.icon, tileFill: Meadow.Pollen.fill,
                               tileInk: Meadow.Pollen.onFill, value: membershipLabel) { page(for: item) }
            } else {
                SettingsRowLabel(title: "Membership", icon: .sparkles, tileFill: Meadow.Pollen.fill,
                                 tileInk: Meadow.Pollen.onFill, value: "Free")
            }
        case .profile:
            SettingsButtonRow(title: item.title, icon: item.icon) { showEditProfile = true }
        case .invite:
            InviteFriendsRow { inviteCode = $0 }
        default:
            SettingsNavRow(title: item.title, icon: item.icon, value: value(for: item)) { page(for: item) }
                .accessibilityIdentifier("settings.\(item.rawValue)")
        }
    }

    private func value(for item: SettingsItem) -> String? {
        switch item {
        case .music: model.settings.provider.displayName
        case .notifications: model.settings.notificationsEnabled ? "On" : "Off"
        case .appearance: model.settings.navigationBarStyle.shortTitle
        default: nil
        }
    }

    @ViewBuilder
    private func page(for item: SettingsItem) -> some View {
        switch item {
        case .plus: PlusSettingsView()
        case .music: MusicSettingsView()
        case .planting: PlantingSettingsView()
        case .notifications: NotificationsSettingsView()
        case .account: AccountSettingsView()
        case .profile: EmptyView()
        case .cosmetics: CosmeticsSettingsView()
        case .privacy: PrivacySafetySettingsView()
        case .appearance: AppearanceSettingsView()
        case .invite: EmptyView()
        case .help: HelpAboutSettingsView()
        case .legal: LegalSettingsView()
        }
    }

    // MARK: - Debug

    #if DEBUG
    /// `MEADOW_SCREEN=settings-<item>` opens that page, `settings-edit` the
    /// profile editor and `settings-invite` the invite sheet, for screenshots.
    private func openDebugScreen() async {
        guard let screen = AppModel.debugScreen, screen.hasPrefix("settings-") else { return }
        let name = String(screen.dropFirst("settings-".count))
        if name == "invite" {
            inviteCode = try? await model.referralCode()
        } else if name == "edit" || name.hasPrefix("edit-") {
            showEditProfile = true
        } else if let item = SettingsItem(rawValue: name.components(separatedBy: "-").first ?? name) {
            // A push from a push on launch is dropped, so it waits a beat.
            try? await Task.sleep(for: .milliseconds(400))
            debugPage = item
        }
    }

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

    // Development only (`FeatureFlags.backendSwitch`). A release build has no
    // backend switch and does not contain these sections (2.5.19).
    @ViewBuilder private var developerSections: some View {
        @Bindable var model = model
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
                NavigationLink {
                    AutoPlantDiagnosticsView()
                } label: {
                    Label("Auto-plant diagnostics", systemImage: "stethoscope")
                }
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
                // from the top of the list. See `AccountSettingsView`.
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
    }
    #endif
}
