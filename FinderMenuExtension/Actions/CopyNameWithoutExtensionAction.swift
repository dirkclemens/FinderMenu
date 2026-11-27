import Foundation

/// Copies file names without their extension, e.g. `Report` for `Report.pdf`, one per line.
/// Only offered for files, and only if at least one of them has an extension.
struct CopyNameWithoutExtensionAction: CopyAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        selection.containsOnlyFiles && selection.items.contains { $0.nameWithoutExtension != $0.name }
    }

    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Copy File Name Without Extension", comment: "Context menu item, one file selected")
        } else {
            String(localized: "Copy \(selection.count) File Names Without Extension", comment: "Context menu item, several files selected")
        }
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map(\.nameWithoutExtension).joined(separator: "\n")
    }
}
