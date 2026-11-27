import Foundation

/// Copies the full path of the selected items, e.g. `/Users/name/Documents/Report.pdf`,
/// one path per line.
struct CopyPathAction: CopyAction {
    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Copy Path", comment: "Context menu item, one item selected")
        } else {
            String(localized: "Copy \(selection.count) Paths", comment: "Context menu item, several items selected")
        }
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map(\.path).joined(separator: "\n")
    }
}
