import Foundation

/// Copies a Terminal command that changes to the folder, e.g. `cd '/Users/name/My Files'`.
/// Only offered for a single folder, which includes the folder shown in a Finder window when
/// its background is right-clicked.
struct CopyChangeDirectoryCommandAction: CopyAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        selection.singleItem?.isFolder == true
    }

    func title(for selection: FinderSelection) -> String {
        String(localized: "Copy “cd” Command", comment: "Context menu item, one folder selected; cd is the Terminal command to change the folder")
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map { "cd " + Shell.quote($0.path) }.joined(separator: "\n")
    }
}
