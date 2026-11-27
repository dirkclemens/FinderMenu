import Foundation

/// The functions in the New Window submenu: open the folder in a new Finder window next to the
/// current one or below it, each taking half of the screen. FinderMenuHelper asks Finder to
/// arrange the windows (see ``HelperAction``).
///
/// Only offered for a single folder: a selected one, the folder of a window background (which
/// then shows twice) or a sidebar entry.
struct NewWindowAction: HelperAction {
    /// `.openWindowSideBySide` or `.openWindowStacked`.
    let function: MenuFunction

    func isAvailable(for selection: FinderSelection) -> Bool {
        guard let folder = selection.singleItem else { return false }
        return folder.isFolder && folder.exists
    }

    func title(for selection: FinderSelection) -> String {
        if function == .openWindowStacked {
            String(localized: "One Above the Other", comment: "Context menu item in the New Window submenu: opens the folder in a new window below the current one")
        } else {
            String(localized: "Side by Side", comment: "Context menu item in the New Window submenu: opens the folder in a new window next to the current one")
        }
    }
}
