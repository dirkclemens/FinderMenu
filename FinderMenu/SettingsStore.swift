import Foundation
import Observation

/// The shared settings as the app shows them. Every change is saved right away, so the Finder
/// extension uses it with the next right-click.
@Observable final class SettingsStore {
    /// The settings file; previews and tests use a different one.
    let fileURL: URL

    private(set) var settings: SharedSettings

    /// Explains why the last change couldn't be made; `nil` if it could.
    private(set) var errorMessage: String?

    init(fileURL: URL = SharedSettings.fileURL) {
        self.fileURL = fileURL
        settings = SharedSettings.load(from: fileURL)
    }

    /// Reads the settings again, e.g. when the app becomes active.
    func reload() {
        settings = SharedSettings.load(from: fileURL)
    }

    /// Applies `change` to the saved settings and saves them.
    func update(_ change: (inout SharedSettings) -> Void) {
        do {
            try SharedSettings.update(at: fileURL, change)
            errorMessage = nil
        } catch {
            errorMessage = String(localized: "The setting could not be saved: \(error.localizedDescription)")
        }
        reload()
    }

    /// Shows a problem that isn't about saving, such as an app that can't be used.
    func report(_ message: String) {
        errorMessage = message
    }
}
