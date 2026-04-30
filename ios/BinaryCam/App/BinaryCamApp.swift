import SwiftUI

@main
struct BinaryCamApp: App {
    @StateObject private var themeStore = ThemeStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themeStore)
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}
