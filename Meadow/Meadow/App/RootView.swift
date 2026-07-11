import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.settings.hasOnboarded {
                MainTabView()
            } else {
                WelcomeView()
            }
        }
        .overlay(alignment: .top) {
            ToastOverlay()
        }
        .task {
            await model.start()
        }
    }
}

struct MainTabView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            Tab("Explore", systemImage: "map.fill") {
                ExploreMapView()
            }
            Tab("Garden", systemImage: "leaf.fill") {
                GardenView()
            }
            Tab("Quests", systemImage: "trophy.fill") {
                QuestsView()
            }
            Tab("Stats", systemImage: "chart.bar.xaxis") {
                StatsView()
            }
            Tab("Profile", systemImage: "person.crop.circle.fill") {
                MyProfileView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory {
            if model.player.nowPlaying != nil {
                NowPlayingBar()
            }
        }
    }
}
