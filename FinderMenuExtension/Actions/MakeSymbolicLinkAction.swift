import Foundation

/// Creates a symbolic link next to each selected item, e.g. `Report.pdf symlink`. The link
/// points to the item by its name alone, so it keeps working when the folder is moved.
/// FinderMenuHelper creates the links (see ``HelperAction``) and selects them in Finder.
///
/// Only offered for selected items that exist on a writable volume; not for the folder of a
/// window background or a sidebar entry, whose link would end up outside the window.
struct MakeSymbolicLinkAction: HelperAction {
    let function = MenuFunction.makeSymbolicLink

    func isAvailable(for selection: FinderSelection) -> Bool {
        !selection.isEmpty && !selection.isTargetedFolder
            && selection.items.allSatisfy { $0.exists && !$0.isOnReadOnlyVolume && $0.path != "/" }
    }

    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Make Symbolic Link", comment: "Context menu item, one item selected")
        } else {
            String(localized: "Make \(selection.count) Symbolic Links", comment: "Context menu item, several items selected")
        }
    }
}
