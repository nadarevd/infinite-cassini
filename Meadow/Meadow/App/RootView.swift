import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let isOnboarding = model.needsAuthentication || !model.settings.hasOnboarded

        return Group {
            if isOnboarding {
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
        // Same idea for the seed the now-playing bar opens: presented from the
        // root, so nothing that re-lays out underneath can take it down.
        .sheet(item: $model.openSeed) { seed in
            SeedDetailSheet(seed: seed)
                .presentationDetents([.medium, .large])
        }
        .task {
            await model.start()
        }
    }
}

enum AppTab: Hashable {
    case explore, garden, feed, profile
    /// Not a destination — selecting it opens the plant sheet.
    case plant
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    @State private var selection: AppTab = .explore
    @State private var showPlant = false
    @State private var showCompose = false

    var body: some View {
        TabView(selection: tabSelection) {
            Tab("Explore", systemImage: "map.fill", value: AppTab.explore) {
                ExploreMapView()
            }
            Tab("Garden", systemImage: "leaf.fill", value: AppTab.garden) {
                GardenView()
            }
            Tab("Meadow", systemImage: "sparkles", value: AppTab.feed) {
                FeedView()
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: AppTab.profile) {
                MyProfileView()
            }

            // The detached button belongs to whichever tab has something to
            // create: a seed on the map, a post in the Meadow. `.search` is the
            // only role iOS 26 renders detached from the bar, and the selection
            // interception below turns it into the right action.
            if selection == .explore || selection == .feed {
                Tab(value: AppTab.plant, role: .search) {
                    Color.clear
                } label: {
                    Label(selection == .feed ? "New post" : "Plant a seed",
                          systemImage: selection == .feed ? "square.and.pencil" : "plus")
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .modifier(NowPlayingAccessory(isPresented: model.player.nowPlaying != nil))
        .sheet(isPresented: $showPlant) {
            MusicSearchSheet()
        }
        .sheet(isPresented: $showCompose) {
            ComposePostView { text, media, seed in
                // A post belongs to the room it was written in. Optional, so a
                // post with no fix still sends — it simply has no room yet.
                let location = model.location.currentCoordinate.map {
                    WriteLocation(latitude: $0.latitude, longitude: $0.longitude,
                                  places: model.placeChain)
                }
                try await model.backend.post(text, media: media, seedID: seed?.id, at: location)
                NotificationCenter.default.post(name: .meadowFeedDidChange, object: nil)
            }
        }
    }

    /// Picking the plant "tab" presents a sheet and leaves you where you were,
    /// rather than navigating to an empty destination.
    private var tabSelection: Binding<AppTab> {
        Binding {
            selection
        } set: { newValue in
            if newValue == .plant, selection == .feed {
                showCompose = true
            } else if newValue == .plant {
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
