import SwiftUI

@main
struct MeadowApp: App {
    /// Only an application delegate is told the APNs device token.
    @UIApplicationDelegateAdaptor(MeadowAppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task {
                    appDelegate.onDeviceToken = { [model] token in model.didReceiveDeviceToken(token) }
                }
                .onChange(of: scenePhase) { _, new in
                    // Back from the background only (it passes through
                    // inactive on the way): launch is `start()`'s job.
                    if new == .background {
                        wasInBackground = true
                        model.views.flush(in: model)
                    }
                    if new == .active, wasInBackground {
                        wasInBackground = false
                        Task { await model.didBecomeActive() }
                    }
                }
        }
    }
}
