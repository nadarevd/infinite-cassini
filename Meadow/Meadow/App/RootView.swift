import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let isOnboarding = model.needsAuthentication || !model.settings.hasOnboarded

        return Group {
            if model.needsAuthentication || !model.settings.hasOnboarded {
                // One flow covers both cases: a first run and a signed-out
                // return land in the same place, at different stages.
                OnboardingFlow()
            } else {
                MainTabView()
            }
        }
        .overlay(alignment: .top) {
            // Onboarding is a closed conversation: quest completions and
            // community chatter interrupting a sign-up form is noise from an
            // account that doesn't exist yet.
            if !isOnboarding { ToastOverlay() }
        }
        // One presentation point for the whole app: any blocked action just
        // sets `model.paywall` and this picks it up.
        .sheet(item: $model.paywall) { reason in
            PaywallView(reason: reason)
        }
        .task {
            await model.start()
        }
    }
}

enum AppTab: Hashable {
    case explore, garden, stats, profile
    /// Not a destination — selecting it opens the plant sheet.
    case plant
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    @State private var selection: AppTab = .explore
    @State private var showPlant = false

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Explore", systemImage: "map.fill", value: AppTab.explore) {
                ExploreMapView()
            }
            Tab("Garden", systemImage: "leaf.fill", value: AppTab.garden) {
                GardenView()
            }
            Tab("Stats", systemImage: "chart.bar.xaxis", value: AppTab.stats) {
                StatsView()
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: AppTab.profile) {
                MyProfileView()
            }

            // Planting is only meaningful on the map, so the detached button
            // comes and goes with the Explore tab. `.search` is the only role
            // iOS 26 renders detached from the bar — the label and the
            // selection interception below make it a plant action.
            if selection == .explore {
                Tab(value: AppTab.plant, role: .search) {
                    Color.clear
                } label: {
                    Label("Plant a seed", systemImage: "plus")
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .modifier(NowPlayingAccessory(isPresented: model.player.nowPlaying != nil))
        .sheet(isPresented: $showPlant) {
            MusicSearchSheet()
        }
    }

    /// Picking the plant "tab" presents a sheet and leaves you where you were,
    /// rather than navigating to an empty destination.
    private var tabSelection: Binding<AppTab> {
        Binding {
            selection
        } set: { newValue in
            if newValue == .plant {
                // Check the allowance before the search sheet, so nobody picks
                // a song only to be blocked at the final step.
                if model.remainingDropsThisWeek.map({ $0 <= 0 }) == true {
                    model.presentPaywall(.dropLimit)
                } else {
                    showPlant = true
                }
            } else {
                selection = newValue
            }
        }
    }
}

/// Attaches the now-playing bar only while a track is loaded. Returning an
/// empty view from the accessory builder still leaves the glass container
/// parked above the tab bar, so the accessory itself has to be switched off.
private struct NowPlayingAccessory: ViewModifier {
    var isPresented: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: isPresented) {
                NowPlayingBar()
            }
        } else {
            // iOS 26.0 has no `isEnabled:` overload — the empty container
            // stays. Raise IPHONEOS_DEPLOYMENT_TARGET to 26.1 to drop this.
            content.tabViewBottomAccessory {
                NowPlayingBar()
            }
        }
    }
}
