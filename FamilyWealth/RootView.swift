import SwiftUI

struct RootView: View {
    @Environment(SessionStore.self) private var store

    var body: some View {
        if store.token == nil {
            LoginView()
        } else {
            MainTabView()
        }
    }
}

private struct MainTabView: View {
    @Environment(SessionStore.self) private var store

    var body: some View {
        TabView {
            OverviewView()
                .tabItem { Label("总览", systemImage: "square.grid.2x2") }
            PlaceholderTabView(
                title: "持仓",
                systemImage: "list.bullet.rectangle",
                message: "持仓页尚未接入，因此这里不展示任何持仓。"
            )
            .tabItem { Label("持仓", systemImage: "list.bullet.rectangle") }
            PlaceholderTabView(
                title: "看盘",
                systemImage: "chart.xyaxis.line",
                message: "看盘页尚未接入，因此这里不展示任何行情。"
            )
            .tabItem { Label("看盘", systemImage: "chart.xyaxis.line") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .task {
            await store.refreshSummary()
        }
    }
}
