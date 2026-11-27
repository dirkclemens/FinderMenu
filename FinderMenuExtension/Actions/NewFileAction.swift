import Foundation

/// The functions in the New File submenu: a text file, a Markdown file, a shell script or an
/// empty file. FinderMenuHelper asks for the name, creates the file in the folder and selects
/// it in Finder (see ``HelperAction``).
///
/// Only offered for a single folder the user may write to: a selected folder, the folder of a
/// window background or a sidebar entry.
struct NewFileAction: HelperAction {
    /// `.newTextFile`, `.newMarkdownFile`, `.newShellScript` or `.newEmptyFile`.
    let function: MenuFunction

    /// The helper asks for the name in a dialog.
    var activatesHelper: Bool {
        true
    }

    func isAvailable(for selection: FinderSelection) -> Bool {
        guard let folder = selection.singleItem else { return false }
        return folder.isFolder && folder.exists && folder.isWritable && !folder.isOnReadOnlyVolume
    }

    func title(for selection: FinderSelection) -> String {
        switch function {
        case .newMarkdownFile:
            String(localized: "Markdown File…", comment: "Context menu item in the New File submenu; a dialog asks for the name")
        case .newShellScript:
            String(localized: "Shell Script…", comment: "Context menu item in the New File submenu; a dialog asks for the name")
        case .newEmptyFile:
            String(localized: "Empty File…", comment: "Context menu item in the New File submenu; a file without extension and content; a dialog asks for the name")
        default:
            String(localized: "Text File…", comment: "Context menu item in the New File submenu; a dialog asks for the name")
        }
    }
}
