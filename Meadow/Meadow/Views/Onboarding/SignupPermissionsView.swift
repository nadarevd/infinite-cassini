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

    /// Where location stands, as the three states the screen is drawn in.
    private enum LocationState { case notAsked, granted, denied }

    private var locationState: LocationState {
        if locationGranted && locationServicesAvailable { return .granted }
        switch model.location.authorizationStatus {
        case .notDetermined where locationServicesAvailable: return .notAsked
        default: return .denied
        }
    }

    var body: some View {
        OnboardingScaffold(
            step: .permissions,
            title: OnboardingStep.permissions.title,
            subtitle: OnboardingStep.permissions.subtitle,
            continueLabel: primaryLabel,
            isBusy: requestingNotifications,
            errorMessage: permissionError,
            continueIdentifier: "signup.continue",
            // Location stays skippable: Meadow is still a place to listen and
            // plant without it, and a wall here loses the people most wary of
            // sharing where they are.
            secondaryLabel: secondaryLabel,
            onSecondary: onContinue,
            onBack: onBack,
            onContinue: primaryAction
        ) {
            SeedsAroundYou(state: graphicState)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Meadow.Space.s)

            VStack(spacing: 0) {
                // No button of its own: the main button is the location
                // action. Two controls asking for the same permission made
                // people wonder whether they had to press both.
                permissionRow(
                    symbol: "location.fill", title: "Location", isOptional: false,
                    reason: locationReason, reasonIsAlert: locationState == .denied,
                    isOn: locationState == .granted, actionLabel: nil, action: {},
                    identifier: "signup.location")

                Rectangle().fill(Meadow.fieldBorder).frame(height: 1)
                    .padding(.leading, 44 + 14)

                permissionRow(
                    symbol: "bell.fill", title: "Notifications", isOptional: true,
                    reason: notificationReason, reasonIsAlert: false,
                    isOn: notificationsOn,
                    actionLabel: notificationActionLabel,
                    action: { Task { await requestNotifications() } },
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

    // MARK: - Main button

    private var primaryLabel: String {
        switch locationState {
        case .notAsked: return "Allow location"
        case .granted:  return OnboardingStep.permissions.continueLabel
        case .denied:   return model.location.authorizationStatus == .restricted
            ? OnboardingStep.permissions.continueLabel : "Open Settings"
        }
    }

    private var secondaryLabel: String? {
        switch locationState {
        case .notAsked: return "Not now"
        case .granted:  return nil
        case .denied:   return model.location.authorizationStatus == .restricted
            ? nil : "Continue without location"
        }
    }

    private func primaryAction() {
        switch locationState {
        case .notAsked: locationAction()
        case .granted:  onContinue()
        case .denied:
            if model.location.authorizationStatus == .restricted { onContinue() } else { openSettings() }
        }
    }

    private var graphicState: SeedsAroundYou.State {
        switch locationState {
        case .notAsked: return .waiting
        case .granted:  return .live
        case .denied:   return .off
        }
    }

    // MARK: - Rows

    private func permissionRow(symbol: String, title: String, isOptional: Bool,
                               reason: String, reasonIsAlert: Bool, isOn: Bool,
                               actionLabel: String?, action: @escaping () -> Void,
                               identifier: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(isOn || !isOptional ? Meadow.accent : Meadow.ink)
                .frame(width: 44, height: 44)
                .background(isOn || !isOptional ? Meadow.accent.opacity(0.16) : Meadow.ink.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Meadow.Space.s) {
                    Text(title).font(.headline).foregroundStyle(Meadow.ink)
                    if isOptional {
                        Text("Optional")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Meadow.inkSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Meadow.ink.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(reasonIsAlert ? Meadow.statusError : Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                // iOS only offers "Always" once when-in-use is granted, so the
                // upgrade is a second, later ask. It is a link in the reason
                // rather than a button: location is already working, this is
                // a refinement of it.
                if title == "Location", model.location.authorizationStatus == .authorizedWhenInUse {
                    Button("Allow while closed") { model.location.requestAlwaysPermission() }
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Meadow.accent)
                        .frame(minHeight: 32)
                        .accessibilityIdentifier("signup.location.always")
                }
            }

            Spacer(minLength: Meadow.Space.s)

            if isOn {
                Label("Allowed", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.statusSuccess)
                    .accessibilityIdentifier("\(identifier).allowed")
            } else if let actionLabel {
                MeadowRowAction(title: actionLabel, isEnabled: !requestingNotifications, action: action)
                    .accessibilityIdentifier(identifier)
                    .accessibilityHint("Opens the iOS permission prompt or Settings. You can continue without it.")
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .contain)
    }

    private var locationReason: String {
        if !locationServicesAvailable { return "Location Services are off. Turn them on in Settings." }
        switch model.location.authorizationStatus {
        case .authorizedAlways:    return "Collecting, even when closed."
        case .authorizedWhenInUse: return "Collecting while open."
        case .restricted:          return "Restricted on this device."
        case .denied:              return "Off. Turn it on in Settings."
        default:                   return "Needed to collect seeds."
        }
    }

    /// Nil until the device has said where notifications stand, so the row
    /// never offers to ask for something already decided.
    private var notificationActionLabel: String? {
        guard let notificationStatus else { return nil }
        return notificationStatus == .denied ? "Settings" : "Allow"
    }

    private var notificationReason: String {
        if notificationStatus == .denied { return "Off. Turn it on in Settings." }
        if notificationsOn, notificationStatus == .provisional { return "Delivered quietly." }
        return "When you pass a seed."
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
            model.analytics.log(.notificationsResult, ["granted": .bool(granted), "surface": .string("onboarding")])
            await refreshPermissions()
            await model.refreshPushRegistration()
        } catch {
            permissionError = "Couldn't open notification settings. Try again, or continue for now."
        }
    }
}

/// You, the rings you collect within, and seeds scattered just outside them.
///
/// Drawn in the state location is in, so the picture argues for the permission
/// and then confirms it: green and still while waiting, a slow pulse once it
/// is on (the rings are listening), grey when it is off — the seeds are still
/// out there, Meadow just cannot see them.
///
/// The seeds are the map's own markers with the tour's real covers in them, so
/// this is a preview of the thing location unlocks rather than a diagram of
/// it. Off, they go grey: still out there, just not visible to you.
struct SeedsAroundYou: View {
    enum State { case waiting, live, off }

    var state: State

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @SwiftUI.State private var pulse = false

    private static let size: CGFloat = 200
    /// Angle (degrees) and distance (fraction of the outer radius) per seed.
    private static let seeds: [(angle: Double, distance: CGFloat)] = [
        (-150, 1.0), (-35, 1.05), (10, 1.3), (60, 0.95), (140, 0.92), (195, 1.25)
    ]
    /// Smaller than on the map: six of them share a 280pt stage.
    private static let markerScale: CGFloat = 0.62

    private var tint: Color { state == .off ? Meadow.inkSecondary : Meadow.accent }

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { ring in
                let diameter = Self.size * [1, 0.66, 0.32][ring]
                Circle()
                    .fill(tint.opacity(state == .off ? 0.06 : 0.08))
                    .overlay(Circle().strokeBorder(tint.opacity(state == .off ? 0.25 : 0.55), lineWidth: 1))
                    .frame(width: diameter, height: diameter)
            }

            if state == .live && !reduceMotion {
                Circle()
                    .strokeBorder(Meadow.accent.opacity(pulse ? 0 : 0.5), lineWidth: 1.5)
                    .frame(width: Self.size, height: Self.size)
                    .scaleEffect(pulse ? 1.18 : 0.4)
            }

            Circle()
                .fill(state == .off ? Meadow.inkSecondary.opacity(0.35) : Meadow.accent)
                .frame(width: 36, height: 36)
                .overlay {
                    Image(systemName: "location.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(state == .off ? Meadow.ink.opacity(0.7) : Meadow.onBrand)
                }

            ForEach(Self.seeds.indices, id: \.self) { index in
                let seed = Self.seeds[index]
                let radius = Self.size / 2 * seed.distance
                let fixtures = TourFixtures.seeds
                SeedMarkerView(seed: fixtures[index % fixtures.count])
                    .scaleEffect(Self.markerScale)
                    .saturation(state == .off ? 0 : 1)
                    .opacity(state == .off ? 0.45 : 1)
                    .offset(x: cos(seed.angle * .pi / 180) * radius,
                            y: sin(seed.angle * .pi / 180) * radius)
            }
        }
        .frame(width: Self.size * 1.5, height: Self.size * 1.25)
        .animation(Meadow.Motion.enter(0.3), value: state)
        .onChange(of: state, initial: true) { _, new in
            pulse = false
            guard new == .live, !reduceMotion else { return }
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state == .off ? "Seeds near you, hidden while location is off"
                                          : "Seeds near you")
    }
}

#Preview("Permissions") {
    SignupPermissionsView(displayName: "Alex Morgan", onBack: {}, onContinue: {})
        .environment(AppModel())
}