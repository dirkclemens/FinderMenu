import AppKit
import FinderSync

/// The action of the menu items, as in `FinderSyncExtension`.
let runAction = NSSelectorFromString("runAction:")

/// The kinds of menus that Finder asks the extension for.
let allMenuKinds: [FIMenuKind] = [.contextualMenuForItems, .contextualMenuForContainer, .contextualMenuForSidebar, .toolbarItemMenu]

/// Builds the menu like `FinderSyncExtension` does.
@MainActor func buildMenu(
    for selection: FinderSelection,
    entries: [MenuEntry] = MenuLayout.entries,
    kind: FIMenuKind = .contextualMenuForItems,
    settings: SharedSettings = SharedSettings()
) -> NSMenu? {
    MenuBuilder(selection: selection, menuKind: kind, action: runAction, settings: settings).makeMenu(from: entries)
}

/// The menu as text, one string per item: `---` for a separator and `Title > A | B` for a
/// submenu. `["nil"]` stands for no menu.
@MainActor func describe(_ menu: NSMenu?) -> [String] {
    guard let menu else { return ["nil"] }
    return menu.items.map { item in
        if item.isSeparatorItem {
            return "---"
        }
        if let submenu = item.submenu {
            return item.title + " > " + describe(submenu).joined(separator: " | ")
        }
        return item.title
    }
}

/// The items of the menu and of all its submenus.
@MainActor func allItems(of menu: NSMenu?) -> [NSMenuItem] {
    (menu?.items ?? []).flatMap { [$0] + allItems(of: $0.submenu) }
}

/// Parts of the expected menus, as ``describe(_:)`` writes them.
///
/// “Copy To”, “Move To” and “Open in Terminal” show what the real settings contain: the
/// destination folders and the chosen terminal app. The tests only read the settings.
enum ExpectedMenu {
    static let levels = "Read & Write | Read Only | No Access"
    static let newWindow = "New Window > Side by Side | One Above the Other"
    static let newFile = "New File > Text File… | Markdown File… | Shell Script… | Empty File…"
    static let folderPermissions = "Permissions > Owner > \(levels) | Group > \(levels) | Everyone > \(levels)"
    static let filePermissions = "Permissions > Make Executable (chmod +x) | --- | Owner > \(levels) | Group > \(levels) | Everyone > \(levels)"

    static var copyTo: String {
        "Copy To > " + destinationTitles
    }

    static var moveTo: String {
        "Move To > " + destinationTitles
    }

    static var openInTerminal: String {
        "Open in " + (TerminalApp.preferred(in: SharedSettings.load())?.name ?? "Terminal")
    }

    private static var destinationTitles: String {
        let destinations = SharedSettings.load().destinations
        let titles = destinations.map { TransferAction.title(of: $0, among: destinations) }
        return (titles + (titles.isEmpty ? [] : ["---"]) + ["Edit Destinations…"]).joined(separator: " | ")
    }
}
