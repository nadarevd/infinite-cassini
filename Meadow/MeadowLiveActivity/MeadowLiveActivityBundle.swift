import SwiftUI
import WidgetKit

/// The extension's only job: the auto-collect Live Activity. No home-screen
/// widgets live here yet.
@main
struct MeadowLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        CollectLiveActivity()
    }
}
