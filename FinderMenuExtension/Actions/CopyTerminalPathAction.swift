import Foundation

/// Copies paths quoted for Terminal, e.g. `'/Users/name/My Files/Report.pdf'`. Several paths
/// are separated by spaces, so they can be pasted as the arguments of a single command.
struct CopyTerminalPathAction: CopyAction {
    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Copy Path for Terminal", comment: "Context menu item, one item selected")
        } else {
            String(localized: "Copy \(selection.count) Paths for Terminal", comment: "Context menu item, several items selected")
        }
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map { Shell.quote($0.path) }.joined(separator: " ")
    }
}
