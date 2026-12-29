import SwiftUI

@main
struct PostheartsApp: App {
    @State private var lightStatusBar = false

    var body: some Scene {
        WindowGroup {
            RootView()
                // The views stay light; only the window turns dark, which
                // turns the status bar text white.
                .environment(\.colorScheme, .light)
                .onPreferenceChange(LightStatusBarKey.self) { lightStatusBar = $0 }
                .preferredColorScheme(lightStatusBar ? .dark : .light)
                .task { await BundleImageCache.warmAll() }
        }
    }
}
