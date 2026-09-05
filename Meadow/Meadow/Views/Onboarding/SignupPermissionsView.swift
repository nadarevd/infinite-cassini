import SwiftUI
import CoreLocation
import UserNotifications

struct SignupPermissionsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let displayName: String
    var avatarImage: UIImage?
    let onBack: () -> Void
    let onContinue: () -> Void

    @State private var notificationStatus: UNAuthorizationStatus?
    @State private var locationServicesAvailable = true
    @State private var requestingNotifications = false
    @State private var permissionError: String?
    @State private var refreshID = UUID()

    private var locationGranted: Bool {
        model.location.authorizationStatus == .authorizedAlways
            || model.location.authorizationStatus == .authorizedWhenInUse
    }

    /// The upgrade that makes a walk count when the app is closed.
    private var collectsInBackground: Bool {
        model.location.authorizationStatus == .authorizedAlways
    }

    private var notificationsGranted: Bool {
        notificationStatus == .authorized || notificationStatus == .provisional
            || notificationStatus == .ephemeral
    }

    private var notificationsOn: Bool { notificationsGranted && model.settings.notificationsEnabled }

    var body: some View {
        OnboardingScaffold(
            step: .permissions,
            title: OnboardingStep.permissions.title,
            subtitle: OnboardingStep.permissions.subtitle ?? "",
            continueLabel: OnboardingStep.permissions.continueLabel,
            isBusy: requestingNotifications,
            footnote: "Your choice. You can continue without either.",
            errorMessage: permissionError,
            onBack: onBack,
            onContinue: onContinue
        ) {
            discoveryIllustration

            VStack(spacing: 0) {
                permissionRow(
                    symbol: "location", title: "Collect while you walk",
                    detail: locationDetail, status: locationStatus,
                    enabled: collectsInBackground && locationServicesAvailable,
                    action: locationAction, actionLabel: locationActionTitle,
                    isDisabled: model.location.authorizationStatus == .restricted,
                    identifier: "signup.location")

                Rectangle().fill(Meadow.border).frame(height: 1).padding(.vertical, 14)

                permissionRow(
                    symbol: "bell", title: "Hear when it connects",
                    detail: notificationDetail, status: notificationLabel,
                    enabled: notificationsOn,
                    action: { Task { await requestNotifications() } },
                    actionLabel: notificationStatus == .denied ? "Open Settings" : "Set up notifications",
                    isDisabled: requestingNotifications || notificationStatus == nil,
                    identifier: "signup.notifications")
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await refreshPermissions() }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: locationGranted)
        .sensoryFeedback(.success, trigger: locationGranted) { _, granted in granted }
        .sensoryFeedback(.success, trigger: notificationsOn) { _, enabled in enabled }
    }

    private var discoveryIllustration: some View {
        HStack(spacing: 8) {
            SignupRadar(covers: Self.nearbyCovers, isLive: locationGranted, diameter: 62)

            Text("\(Int(GameRules.discoveryRadius)) meters\nof possibility.")
                .font(.title3.weight(.semibold))
                .foregroundStyle(Meadow.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Meadow.surfaceRaised, in: RoundedRectangle(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    /// Three of the tour's records, so the radar shows what is actually out
    /// there rather than a music glyph standing in for it.
    static let nearbyCovers = ["TourArtSOS", "TourArtVolumeAlpha", "TourArtLoveMaze"]

    private func permissionRow(symbol: String, title: String, detail: String,
                               status: String, enabled: Bool, action: @escaping () -> Void,
                               actionLabel: String, isDisabled: Bool, identifier: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            // On is green and filled; off is an outline waiting to be filled.
            // The two used to differ only by a faint tint, so a set-up step
            // looked identical to one still to do.
            Image(systemName: enabled ? "checkmark" : symbol)
                .font(.body.weight(.bold))
                .foregroundStyle(enabled ? Meadow.onAccent : Meadow.inkSecondary)
                .frame(width: 44, height: 44)
                .background {
                    if enabled {
                        Circle().fill(Meadow.accent)
                    } else {
                        Circle().fill(Meadow.field)
                            .overlay(Circle().strokeBorder(Meadow.border, lineWidth: 1))
                    }
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(.headline).foregroundStyle(Meadow.ink)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if enabled || isDisabled {
                    Label(status, systemImage: enabled ? "checkmark.circle.fill" : "info.circle")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(enabled ? Meadow.accent : Meadow.inkSecondary)
                        .padding(.top, 3)
                }

                if !enabled {
                    // A real button. This was plain tappable text, which read
                    // as a caption and got skipped.
                    Button(action: action) {
                        HStack(spacing: 7) {
                            Text(actionLabel).font(.subheadline.weight(.semibold))
                            Image(systemName: "arrow.up.right").font(.caption.weight(.bold))
                        }
                        .foregroundStyle(Meadow.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Meadow.accent.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .disabled(isDisabled)
                    .opacity(isDisabled ? 0.5 : 1)
                    .padding(.top, 3)
                    .accessibilityIdentifier(identifier)
                    .accessibilityHint("Opens iOS permission choices or Settings. Your choice does not prevent account creation.")
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var locationStatus: String {
        if !locationServicesAvailable { return "Location Services are off" }
        switch model.location.authorizationStatus {
        case .authorizedAlways: return "Collecting, even with Meadow closed"
        case .authorizedWhenInUse: return "Collecting while Meadow is open"
        case .restricted: return "Restricted on this device"
        case .denied: return "Off in Settings"
        default: return "Not set up"
        }
    }

    private var locationDetail: String {
        if !locationServicesAvailable {
            return "Location Services are off on this device. You can turn them on in Settings → Privacy & Security."
        }
        switch model.location.authorizationStatus {
        case .denied:
            return "Location is off. Enable it in Settings to discover nearby seeds, or continue for now."
        case .restricted:
            return "This device restricts location access. You can still finish setting up your profile."
        case .authorizedWhenInUse:
            return "Seeds within \(Int(GameRules.discoveryRadius))m are picked up as you pass them — but only while Meadow is open. Allow it always and a walk counts either way."
        case .authorizedAlways:
            return "Seeds within \(Int(GameRules.discoveryRadius))m are picked up as you pass them, even with Meadow closed. Your walk fills your garden on its own."
        default:
            return "Seeds within \(Int(GameRules.discoveryRadius))m are picked up as you pass them. Allow location always and that keeps happening with Meadow closed."
        }
    }

    private var locationActionTitle: String {
        if model.location.authorizationStatus == .denied || !locationServicesAvailable {
            return "Open Settings"
        }
        return model.location.authorizationStatus == .authorizedWhenInUse
            ? "Allow while closed" : "Set up location"
    }

    private var notificationDetail: String {
        if notificationStatus == .denied {
            return "Notifications are off. Change this in Settings, or leave your walks quiet."
        }
        return "Seed pickups and completed quests. A connection, not a distraction."
    }

    private var notificationLabel: String {
        if requestingNotifications { return "Waiting for your choice…" }
        if notificationStatus == nil { return "Checking device settings…" }
        if notificationsOn {
            return notificationStatus == .provisional ? "Delivered quietly" : "You're in the loop"
        }
        return "Not set up"
    }

    private func locationAction() {
        if model.location.authorizationStatus == .denied || !locationServicesAvailable {
            openSettings()
        } else if model.location.authorizationStatus == .authorizedWhenInUse {
            // iOS only offers "Always" once when-in-use is granted, so the
            // second tap escalates rather than asking again for what it has.
            model.location.requestAlwaysPermission()
        } else {
            model.location.requestPermission()
        }
    }

    private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    @MainActor
    private func refreshPermissions() async {
        let id = UUID()
        refreshID = id
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        let servicesAvailable = await Task.detached {
            CLLocationManager.locationServicesEnabled()
        }.value
        guard !Task.isCancelled, id == refreshID else { return }
        notificationStatus = settings.authorizationStatus
        // OS authorization and Meadow's delivery preference are distinct.
        // Merely visiting this screen must not opt someone into notifications.
        if !notificationsGranted { model.settings.notificationsEnabled = false }
        locationServicesAvailable = servicesAvailable
    }

    @MainActor
    private func requestNotifications() async {
        guard !requestingNotifications else { return }
        if notificationStatus == .denied { openSettings(); return }
        requestingNotifications = true
        permissionError = nil
        defer { requestingNotifications = false }
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            model.settings.notificationsEnabled = granted
            await refreshPermissions()
        } catch {
            permissionError = "Couldn't open notification settings. Try again, or continue for now."
        }
    }
}

#Preview("Permissions") {
    SignupPermissionsView(displayName: "Alex Morgan", onBack: {}, onContinue: {})
        .environment(AppModel())
}