import SwiftUI

@main
struct MeadowApp: App {
    /// Only an application delegate is told the APNs device token.
    @UIApplicationDelegateAdaptor(MeadowAppDelegate.self) private var appDelegate
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task {
                    appDelegate.onDeviceToken = { [model] token in model.didReceiveDeviceToken(token) }
                }
        }
    }
}
