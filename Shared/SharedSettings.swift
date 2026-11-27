import Foundation

/// Settings that the FinderMenu app writes and the Finder extension reads.
///
/// App and extension are sandboxed and can't share `UserDefaults` directly. App Groups would
/// need a Team ID in the signature, which ad-hoc signed releases don't have. The settings
/// therefore live in a small property list outside the sandbox containers, in
/// `~/Library/Application Support/de.adcore.FinderMenu/`. Temporary exception entitlements allow
/// the app to write there and the extension to read there (see the `.entitlements` files).
///
/// New settings must be optional, so that files written by older versions can still be read.
nonisolated struct SharedSettings: Codable, Equatable, Sendable {
    /// Bundle identifier of the app that "Open in Terminal" uses; `nil` stands for Terminal.
    var terminalBundleIdentifier: String?

    /// Raw values of the functions that are switched off and don't appear in the menu;
    /// `nil` if all are switched on.
    var hiddenFunctions: [String]?

    /// The folders that “Copy To” and “Move To” offer, in menu order; `nil` if there are none yet.
    var destinationFolders: [DestinationFolder]?

    /// ``destinationFolders``, empty if there are none.
    var destinations: [DestinationFolder] {
        destinationFolders ?? []
    }

    static let fileURL = URL(filePath: HomeDirectory.path)
        .appending(path: "Library/Application Support/de.adcore.FinderMenu/Settings.plist")

    /// Whether the function appears in the menu. New functions do until they are switched off.
    func isVisible(_ function: MenuFunction) -> Bool {
        !(hiddenFunctions ?? []).contains(function.rawValue)
    }

    mutating func setVisible(_ isVisible: Bool, for function: MenuFunction) {
        var hidden = Set(hiddenFunctions ?? [])
        if isVisible {
            hidden.remove(function.rawValue)
        } else {
            hidden.insert(function.rawValue)
        }
        hiddenFunctions = hidden.isEmpty ? nil : hidden.sorted()
    }

    /// The saved settings, or the defaults if nothing has been saved or the file can't be read.
    static func load(from url: URL = fileURL) -> SharedSettings {
        guard let data = try? Data(contentsOf: url),
              let settings = try? PropertyListDecoder().decode(SharedSettings.self, from: data)
        else { return SharedSettings() }
        return settings
    }

    func save(to url: URL = Self.fileURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .xml
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    /// Reads the saved settings, applies `change` and saves them again, so that changes made
    /// elsewhere in the meantime aren't lost.
    static func update(at url: URL = fileURL, _ change: (inout SharedSettings) -> Void) throws {
        var settings = load(from: url)
        change(&settings)
        try settings.save(to: url)
    }
}
