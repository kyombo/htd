import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        TabView(selection: $store.selectedTab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(0)
            SitesView()
                .tabItem { Label("Sites", systemImage: "globe") }
                .tag(1)
            LiveView()
                .tabItem { Label("Live", systemImage: "play.tv.fill") }
                .tag(2)
            StakesView()
                .tabItem { Label("Stakes", systemImage: "chart.bar.fill") }
                .tag(3)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(4)
        }
        .tint(Theme.emerald)
    }
}
