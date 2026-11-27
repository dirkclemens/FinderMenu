import Foundation
import UniformTypeIdentifiers

/// Launches an app, a script or another executable file with administrator rights (`sudo`) in
/// the terminal app chosen in the FinderMenu app. The terminal asks for the password and shows
/// what the program prints. FinderMenuHelper writes the script that does this (see
/// ``HelperAction``).
///
/// Only offered for a single selected app or executable file. Scripts that aren't executable
/// yet can be made so with “Make Executable (chmod +x)”.
struct LaunchAsAdministratorAction: HelperAction {
    let function = MenuFunction.launchAsAdministrator

    func isAvailable(for selection: FinderSelection) -> Bool {
        guard !selection.isTargetedFolder, let item = selection.singleItem, item.exists else { return false }
        if item.conforms(to: .applicationBundle) {
            return true
        }
        return !item.isDirectory && (item.permissions ?? 0) & 0o111 != 0
    }

    func title(for selection: FinderSelection) -> String {
        String(localized: "Launch as Administrator", comment: "Context menu item for an app or executable file; runs it with sudo in Terminal")
    }
}
