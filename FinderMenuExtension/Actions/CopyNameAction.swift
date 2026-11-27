import Foundation

/// Copies only the name of the selected items, e.g. `Report.pdf`, one name per line.
struct CopyNameAction: CopyAction {
    func title(for selection: FinderSelection) -> String {
        let count = selection.count
        if selection.containsOnlyFolders {
            return count == 1
                ? String(localized: "Copy Folder Name", comment: "Context menu item, one folder selected")
                : String(localized: "Copy \(count) Folder Names", comment: "Context menu item, several folders selected")
        }
        if selection.containsOnlyFiles {
            return count == 1
                ? String(localized: "Copy File Name", comment: "Context menu item, one file selected")
                : String(localized: "Copy \(count) File Names", comment: "Context menu item, several files selected")
        }
        return String(localized: "Copy \(count) Names", comment: "Context menu item, files and folders selected")
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map(\.name).joined(separator: "\n")
    }
}
