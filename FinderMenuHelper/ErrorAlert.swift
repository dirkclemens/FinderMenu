import AppKit

/// Tells the user that a function failed. The helper has no other way to do so, because it
/// runs in the background.
enum ErrorAlert {
    @MainActor static func show(_ error: Error, for function: MenuFunction) {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.activate()

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "“\(String(localized: function.name))” didn’t work.", comment: "Title of an error message; the placeholder is the name of a function")
        alert.informativeText = error.localizedDescription
        alert.icon = NSWorkspace.shared.icon(forFile: mainApplicationURL.path(percentEncoded: false))
        alert.runModal()
    }

    /// `FinderMenu.app`, which contains the helper in `Contents/Helpers`.
    private static var mainApplicationURL: URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
