import AppKit

/// An app that "Open in Terminal" can open folders with.
nonisolated struct TerminalApp: Identifiable, Hashable, Sendable {
    let bundleIdentifier: String
    let url: URL

    /// Terminal apps that open a folder passed to them in a new window or tab, in the order in
    /// which the settings list them. Other apps can be chosen in the app's settings, too.
    static let knownBundleIdentifiers = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "com.mitchellh.ghostty",
        "dev.warp.Warp-Stable",
        "com.github.wez.wezterm",
    ]

    /// Used when nothing is set or the chosen app isn't installed (anymore).
    static let defaultBundleIdentifier = "com.apple.Terminal"

    /// The installed app with the bundle identifier, or `nil` if there is none.
    init?(bundleIdentifier: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else { return nil }
        self.bundleIdentifier = bundleIdentifier
        self.url = url
    }

    var id: String { bundleIdentifier }

    /// The app's name as Finder shows it, e.g. `iTerm`.
    var name: String {
        FileManager.default.displayName(atPath: url.path(percentEncoded: false))
    }

    /// The app's icon in menu size.
    var icon: NSImage {
        let icon = NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// The known terminal apps that are installed.
    static var installed: [TerminalApp] {
        knownBundleIdentifiers.compactMap(TerminalApp.init(bundleIdentifier:))
    }

    /// The app chosen in the settings, or Terminal if none is chosen or the chosen app isn't
    /// installed (anymore).
    static func preferred(in settings: SharedSettings) -> TerminalApp? {
        settings.terminalBundleIdentifier.flatMap(TerminalApp.init(bundleIdentifier:))
            ?? TerminalApp(bundleIdentifier: defaultBundleIdentifier)
    }
}
