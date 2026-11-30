import AboutKit
import SwiftUI

/// Container app for the Finder extension. It shows whether the extension is enabled and holds
/// the settings; the functions themselves live in the FinderMenuExtension target.
@main struct MyApp: App {
    @State private var store = SettingsStore()

    init() {
        // No network calls while the app hosts unit tests.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            UpdateChecker.checkForUpdate()
        }
    }

    var body: some Scene {
        Window("FinderMenu", id: "main") {
            ContentView()
                .environment(store)
        }
        .windowResizability(.contentSize)
        .commands {
            AboutCommands(configuration: .app)
        }
    }
}
