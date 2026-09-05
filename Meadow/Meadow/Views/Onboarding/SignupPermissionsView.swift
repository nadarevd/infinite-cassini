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
            continueLabel: "Start wandering",
            isBusy: requestingNotifications,
            footnote: "Your choice. You can continue without either.",
            errorMessage: permissionError,
            onBack: onBack,
            onContinue: onContinue
        ) {
            discoveryIllustration

            VStack(spacing: 0) {
                permissionRow(
                    symbol: "location", title: "Find music around you",
                    detail: locationDetail, status: locationStatus,
                    enabled: locationGranted && locationServicesAvailable,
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
            ZStack {
                ForEach(0..<3) { index in
                    Circle()
                        .stroke(Meadow.ink.opacity(index == 0 ? 0.16 : 0.08),
                                style: StrokeStyle(lineWidth: 1, dash: index == 2 ? [3, 5] : []))
                        .frame(width: CGFloat(96 + index * 64), height: CGFloat(96 + index * 64))
                }
                Circle()
                    .fill(Meadow.accent.opacity(locationGranted ? 0.16 : 0.07))
                    .frame(width: 158, height: 158)
                SignupPortrait(name: displayName, image: avatarImage, size: 60)
                    .overlay(Circle().strokeBorder(Meadow.surface, lineWidth: 4))
                    .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                ForEach(Array(Self.nearbyCovers.enumerated()), id: \.offset) { index, cover in
                    seedPoint(cover, at: Self.nearbyPositions[index])
                }
            }
            .scaleEffect(0.52)
            .frame(width: 120, height: 120)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text("\(Int(GameRules.discoveryRadius)) meters\nof possibility.")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Meadow.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Meadow.surfaceRaised, in: RoundedRectangle(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    /// Three of the tour's records, so the radar shows what is actually out
    /// there rather than a music glyph standing in for it.
    private static let nearbyCovers = ["TourArtSOS", "TourArtVolumeAlpha", "TourArtLoveMaze"]
    private static let nearbyPositions: [CGPoint] = [
        CGPoint(x: -77, y: -44), CGPoint(x: 80, y: 32), CGPoint(x: -42, y: 78),
    ]

    private func seedPoint(_ cover: String, at point: CGPoint) -> some View {
        Image(cover)
            .resizable()
            .scaledToFill()
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.9), lineWidth: 2))
            .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
            // Dimmed until location is on: these are the seeds you cannot see
            // yet, which is the whole argument the screen is making.
            .saturation(locationGranted ? 1 : 0.15)
            .opacity(locationGranted ? 1 : 0.55)
            .rotationEffect(.degrees(point.x < 0 ? -10 : 10))
            .offset(x: point.x, y: point.y)
    }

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
        case .authorizedAlways, .authorizedWhenInUse: return "Ready for your next walk"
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
        default:
            return "Find seeds within \(Int(GameRules.discoveryRadius))m. Location is used only while Meadow is open."
        }
    }

    private var locationActionTitle: String {
        model.location.authorizationStatus == .denied || !locationServicesAvailable
            ? "Open Settings" : "Set up location"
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