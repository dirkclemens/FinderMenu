import AppKit
import FinderSync
import os

/// Principal class of the Finder Sync extension (see `NSExtensionPrincipalClass` in Info.plist).
///
/// Finder asks this object for a menu whenever the user right-clicks files, folders, the
/// background of a Finder window or an item in the sidebar. ``MenuBuilder`` assembles the
/// menu from ``MenuLayout/entries``, leaving out the functions that are switched off in the
/// settings; each function's action decides itself whether it applies to the selection.
final class FinderSyncExtension: FIFinderSync {

    private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "FinderSyncExtension")

    override init() {
        super.init()
        logger.info("Extension launched from \(Bundle.main.bundlePath, privacy: .public)")

        // Finder only asks for menus inside monitored directories, so monitor the whole
        // file system plus every mounted volume, and keep that list up to date.
        updateMonitoredDirectories()
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            workspaceCenter.addObserver(self, selector: #selector(volumesDidChange(_:)), name: name, object: nil)
        }
    }

    // MARK: - Context menu

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let selection = FinderSelection.current(for: menuKind)
        guard !selection.isEmpty else { return nil }

        let builder = MenuBuilder(selection: selection, menuKind: menuKind, action: #selector(runAction(_:)),
                                  settings: SharedSettings.load())
        return builder.makeMenu(from: MenuLayout.entries)
    }

    /// Called by Finder when the user chooses one of the menu items built above.
    @IBAction func runAction(_ sender: AnyObject?) {
        guard let menuItem = sender as? NSMenuItem, let tag = MenuItemTag(rawValue: menuItem.tag) else {
            logger.error("Received a menu action that does not belong to any function")
            return
        }

        let selection = FinderSelection.current(for: tag.menuKind)
        guard !selection.isEmpty else { return }
        logger.info("Running \(tag.function.rawValue, privacy: .public) for \(selection.count) item(s)")
        if let variant = tag.variant {
            tag.function.action.perform(on: selection, variant: variant)
        } else {
            tag.function.action.perform(on: selection)
        }
    }

    // MARK: - Monitored directories

    @objc private func volumesDidChange(_ notification: Notification) {
        updateMonitoredDirectories()
    }

    private func updateMonitoredDirectories() {
        var directories: Set<URL> = [URL(filePath: "/")]
        if let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) {
            directories.formUnion(volumes)
        }
        FIFinderSyncController.default().directoryURLs = directories
    }
}

extension FinderSelection {
    /// The items that a menu of the given kind refers to.
    ///
    /// `FIFinderSyncController` only returns meaningful values while Finder builds the menu
    /// or runs one of its actions.
    static func current(for menuKind: FIMenuKind) -> FinderSelection {
        let controller = FIFinderSyncController.default()
        let selectedURLs = controller.selectedItemURLs() ?? []
        let targetedURLs = controller.targetedURL().map { [$0] } ?? []

        switch menuKind {
        case .contextualMenuForItems:
            // All selected items; the right-clicked item is part of the selection.
            return FinderSelection(urls: selectedURLs.isEmpty ? targetedURLs : selectedURLs)
        case .contextualMenuForContainer, .contextualMenuForSidebar:
            // The folder whose window background or sidebar entry was right-clicked.
            return FinderSelection(urls: targetedURLs, isTargetedFolder: true)
        default:
            return FinderSelection(urls: selectedURLs)
        }
    }
}
