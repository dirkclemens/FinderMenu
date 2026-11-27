import SwiftUI

/// Container app for the Finder extension. It shows whether the extension is enabled and holds
/// the settings; the functions themselves live in the FinderMenuExtension target.
@main struct MyApp: App {
    @State private var store = SettingsStore()

    var body: some Scene {
        Window("FinderMenu", id: "main") {
            ContentView()
                .environment(store)
        }
        .windowResizability(.contentSize)
    }
}
