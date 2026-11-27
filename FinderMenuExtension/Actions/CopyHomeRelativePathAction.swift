import Foundation

/// Copies paths with `~` in place of the home folder, e.g. `~/Documents/Report.pdf`, one per
/// line. Only offered if at least one item is inside the home folder.
struct CopyHomeRelativePathAction: CopyAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        selection.items.contains { HomeDirectory.contains($0.path) }
    }

    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Copy Path with ~", comment: "Context menu item, one item selected; ~ stands for the home folder")
        } else {
            String(localized: "Copy \(selection.count) Paths with ~", comment: "Context menu item, several items selected; ~ stands for the home folder")
        }
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map { HomeDirectory.abbreviate($0.path) }.joined(separator: "\n")
    }
}
