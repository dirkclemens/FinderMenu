import AppKit
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "OpenInTerminalAction")

/// Opens the selected folders in the terminal app chosen in the FinderMenu app, Terminal by
/// default. Only offered if all selected items are folders, which includes the folder shown in
/// a Finder window when its background is right-clicked.
///
/// Passing a folder to another app requires read access to it. The sandbox only grants that
/// through the temporary exception in `FinderMenuExtension.entitlements`.
struct OpenInTerminalAction: FinderAction {
    /// The settings file that names the terminal app; tests use a different one.
    let settingsURL: URL

    init(settingsURL: URL = SharedSettings.fileURL) {
        self.settingsURL = settingsURL
    }

    func isAvailable(for selection: FinderSelection) -> Bool {
        selection.containsOnlyFolders
    }

    func title(for selection: FinderSelection) -> String {
        let appName = terminal?.name ?? "Terminal"
        if selection.count == 1 {
            return String(localized: "Open in \(appName)", comment: "Context menu item, one folder selected; the placeholder is a terminal app such as Terminal or iTerm")
        } else {
            return String(localized: "Open \(selection.count) Folders in \(appName)", comment: "Context menu item, several folders selected; the second placeholder is a terminal app such as Terminal or iTerm")
        }
    }

    func image(for selection: FinderSelection) -> NSImage? {
        terminal?.icon
    }

    func perform(on selection: FinderSelection) {
        guard let terminal else {
            logger.error("No terminal app found")
            return
        }
        let folders = selection.items.map(\.url)
        NSWorkspace.shared.open(folders, withApplicationAt: terminal.url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error {
                logger.error("Could not open \(folders.count) folder(s) with \(terminal.bundleIdentifier, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// The terminal app chosen in the settings.
    private var terminal: TerminalApp? {
        TerminalApp.preferred(in: SharedSettings.load(from: settingsURL))
    }
}
