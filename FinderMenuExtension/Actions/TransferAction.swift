import AppKit
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "TransferAction")

/// “Copy To” and “Move To”: copy or move the selected items into one of the destination folders
/// chosen in the FinderMenu app. Each folder is a menu item of its own (see
/// ``FinderAction/variants(for:)``), followed by “Edit Destinations…”, which opens the app.
/// FinderMenuHelper copies or moves (see ``HelperRequest``), connects network shares that aren't
/// connected and never overwrites: taken names get a number, as with “Keep Both” in Finder.
///
/// Only offered for selected items that exist, not for the folder of a window background or a
/// sidebar entry. “Move To” also needs the items' folders to be writable, because the items
/// leave them.
struct TransferAction: FinderAction {
    /// `.copyToFolder` or `.moveToFolder`.
    let function: MenuFunction

    /// The settings file with the destination folders; tests use a different one.
    let settingsURL: URL

    init(function: MenuFunction, settingsURL: URL = SharedSettings.fileURL) {
        self.function = function
        self.settingsURL = settingsURL
    }

    /// The variant of “Edit Destinations…”, after the variants of the folders.
    static let editVariant = MenuItemTag.variantSlots - 2

    func isAvailable(for selection: FinderSelection) -> Bool {
        guard !selection.isEmpty, !selection.isTargetedFolder, selection.items.allSatisfy(\.exists) else { return false }
        guard function == .moveToFolder else { return true }
        let folders = Set(selection.items.map { $0.url.deletingLastPathComponent().plainPath })
        return selection.items.allSatisfy { !$0.isOnReadOnlyVolume }
            && folders.allSatisfy { FinderItem(url: URL(filePath: $0)).isWritable }
    }

    func title(for selection: FinderSelection) -> String {
        if function == .moveToFolder {
            String(localized: "Move To", comment: "Context menu item that opens a submenu with destination folders")
        } else {
            String(localized: "Copy To", comment: "Context menu item that opens a submenu with destination folders")
        }
    }

    func variants(for selection: FinderSelection) -> [ActionVariant]? {
        let destinations = SharedSettings.load(from: settingsURL).destinations
        var variants = destinations.prefix(Self.editVariant).enumerated().map { index, destination in
            ActionVariant(index: index, title: Self.title(of: destination, among: destinations), image: Self.image(of: destination))
        }
        variants.append(.separator)
        variants.append(ActionVariant(
            index: Self.editVariant,
            title: String(localized: "Edit Destinations…", comment: "Last item of the Copy To and Move To submenus; opens the FinderMenu app"),
            image: NSImage(systemSymbolName: "folder.badge.gearshape", accessibilityDescription: nil)))
        return variants
    }

    func perform(on selection: FinderSelection) {
        // Only the variants run something.
    }

    func perform(on selection: FinderSelection, variant index: Int) {
        if index == Self.editVariant {
            NSWorkspace.shared.openApplication(at: Self.mainApplicationURL, configuration: NSWorkspace.OpenConfiguration())
            return
        }
        let destinations = SharedSettings.load(from: settingsURL).destinations
        guard destinations.indices.contains(index), let argument = try? JSONEncoder().encode(destinations[index]) else {
            logger.error("No destination folder \(index)")
            return
        }
        HelperClient.run(HelperRequest(function: function, paths: selection.items.map(\.path), argument: String(decoding: argument, as: UTF8.self)))
    }

    /// The folder's name as Finder shows it, e.g. “Dokumente”; with the name of the folder above
    /// it if another destination has the same name.
    static func title(of destination: DestinationFolder, among destinations: [DestinationFolder]) -> String {
        let name = FileManager.default.fileExists(atPath: destination.path)
            ? FileManager.default.displayName(atPath: destination.path)
            : destination.name
        guard destinations.filter({ $0.name == destination.name }).count > 1 else { return name }
        let parent = URL(filePath: destination.path).deletingLastPathComponent().lastPathComponent
        return "\(name) (\(parent))"
    }

    /// The folder's icon; a server for a share that isn't connected, a question mark for a
    /// folder that is gone.
    static func image(of destination: DestinationFolder) -> NSImage? {
        guard FileManager.default.fileExists(atPath: destination.path) else {
            return NSImage(systemSymbolName: destination.isOnNetworkShare ? "server.rack" : "questionmark.folder", accessibilityDescription: nil)
        }
        let icon = NSWorkspace.shared.icon(forFile: destination.path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    /// `FinderMenu.app`; the extension is `FinderMenu.app/Contents/PlugIns/FinderMenuExtension.appex`.
    static var mainApplicationURL: URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }
}
