import Foundation

/// A function that FinderMenu can add to Finder's context menu.
///
/// The cases describe how the app and the menu present a function. The Finder extension maps
/// each case to the action that implements it (`MenuFunction+Action.swift`). The raw value
/// identifies the function in the settings, e.g. when it is switched off, so it must never change.
///
/// Texts use the `Shared` string table (`Shared/Shared.xcstrings`), which both targets include.
nonisolated enum MenuFunction: String, CaseIterable, Codable, Sendable {
    case openInTerminal
    case openOnGitHub
    case makeSymbolicLink
    case copyPath
    case copyName
    case copyNameWithoutExtension
    case copyHomeRelativePath
    case copyTerminalPath
    case copyChangeDirectoryCommand
    case copyMarkdownLink

    /// The function's name in the app's settings.
    var name: LocalizedStringResource {
        switch self {
        case .openInTerminal:
            LocalizedStringResource("Open in Terminal", table: "Shared", comment: "Name of a context menu function in the settings")
        case .openOnGitHub:
            LocalizedStringResource("Open on GitHub", table: "Shared", comment: "Name of a context menu function in the settings; opens the page of the repository on github.com in the browser")
        case .makeSymbolicLink:
            LocalizedStringResource("Make Symbolic Link", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyPath:
            LocalizedStringResource("Copy Path", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyName:
            LocalizedStringResource("Copy File Name", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyNameWithoutExtension:
            LocalizedStringResource("Copy File Name Without Extension", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyHomeRelativePath:
            LocalizedStringResource("Copy Path with ~", table: "Shared", comment: "Name of a context menu function in the settings; ~ stands for the home folder")
        case .copyTerminalPath:
            LocalizedStringResource("Copy Path for Terminal", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyChangeDirectoryCommand:
            LocalizedStringResource("Copy “cd” Command", table: "Shared", comment: "Name of a context menu function in the settings; cd is the Terminal command to change the folder")
        case .copyMarkdownLink:
            LocalizedStringResource("Copy Markdown Link", table: "Shared", comment: "Name of a context menu function in the settings")
        }
    }

    /// Name of the SF Symbol shown in the settings and next to the menu item.
    var symbolName: String {
        switch self {
        case .openInTerminal: "apple.terminal"
        case .openOnGitHub: "chevron.left.forwardslash.chevron.right"
        case .makeSymbolicLink: "link.badge.plus"
        case .copyPath: "doc.on.clipboard"
        case .copyName: "textformat"
        case .copyNameWithoutExtension: "textformat.abc"
        case .copyHomeRelativePath: "house"
        case .copyTerminalPath: "terminal"
        case .copyChangeDirectoryCommand: "apple.terminal"
        case .copyMarkdownLink: "link"
        }
    }

    /// An example of the result, shown verbatim in the settings; `nil` if there is none.
    var example: LocalizedStringResource? {
        switch self {
        case .openInTerminal:
            nil
        case .openOnGitHub:
            LocalizedStringResource("https://github.com/name/Project", table: "Shared", comment: "Example of an opened repository page on github.com; translate the repository name")
        case .makeSymbolicLink:
            LocalizedStringResource("Report.pdf symlink → Report.pdf", table: "Shared", comment: "Example of a new symbolic link and the item it points to; translate “Report” and “symlink” like the app does")
        case .copyPath:
            LocalizedStringResource("/Users/name/Documents/Report.pdf", table: "Shared", comment: "Example of a copied path; translate the file name")
        case .copyName:
            LocalizedStringResource("Report.pdf", table: "Shared", comment: "Example of a copied file name; translate the file name")
        case .copyNameWithoutExtension:
            LocalizedStringResource("Report", table: "Shared", comment: "Example of a copied file name without extension; translate the file name")
        case .copyHomeRelativePath:
            LocalizedStringResource("~/Documents/Report.pdf", table: "Shared", comment: "Example of a copied path; translate the file name")
        case .copyTerminalPath:
            LocalizedStringResource("'/Users/name/My Files/Report.pdf'", table: "Shared", comment: "Example of a path quoted for Terminal; translate the folder and file names")
        case .copyChangeDirectoryCommand:
            LocalizedStringResource("cd '/Users/name/My Files'", table: "Shared", comment: "Example of a copied Terminal command; translate the folder name")
        case .copyMarkdownLink:
            LocalizedStringResource("[Report.pdf](file:///Users/name/Report.pdf)", table: "Shared", comment: "Example of a copied Markdown link; translate the file name")
        }
    }
}
