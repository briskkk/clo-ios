import SwiftUI

@main
struct FamilyWealthApp: App {
    @State private var store = SessionStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, Locale(identifier: "zh_Hans"))
                .tint(MarketStyle.ink)
        }
    }
}
