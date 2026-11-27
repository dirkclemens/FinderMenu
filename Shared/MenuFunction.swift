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
    case openWindowSideBySide
    case openWindowStacked
    case launchAsAdministrator
    case newTextFile
    case newMarkdownFile
    case newShellScript
    case newEmptyFile
    case makeSymbolicLink
    case copyToFolder
    case moveToFolder
    case makeExecutable
    case removeExecutable
    case ownerReadWrite
    case ownerReadOnly
    case ownerNoAccess
    case groupReadWrite
    case groupReadOnly
    case groupNoAccess
    case everyoneReadWrite
    case everyoneReadOnly
    case everyoneNoAccess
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
        case .openWindowSideBySide:
            LocalizedStringResource("New Window Side by Side", table: "Shared", comment: "Name of a context menu function in the settings")
        case .openWindowStacked:
            LocalizedStringResource("New Window One Above the Other", table: "Shared", comment: "Name of a context menu function in the settings")
        case .launchAsAdministrator:
            LocalizedStringResource("Launch as Administrator", table: "Shared", comment: "Name of a context menu function in the settings")
        case .newTextFile:
            LocalizedStringResource("New Text File", table: "Shared", comment: "Name of a context menu function in the settings")
        case .newMarkdownFile:
            LocalizedStringResource("New Markdown File", table: "Shared", comment: "Name of a context menu function in the settings")
        case .newShellScript:
            LocalizedStringResource("New Shell Script", table: "Shared", comment: "Name of a context menu function in the settings")
        case .newEmptyFile:
            LocalizedStringResource("New Empty File", table: "Shared", comment: "Name of a context menu function in the settings")
        case .makeSymbolicLink:
            LocalizedStringResource("Make Symbolic Link", table: "Shared", comment: "Name of a context menu function in the settings")
        case .copyToFolder:
            LocalizedStringResource("Copy To", table: "Shared", comment: "Name of a context menu function in the settings; copies items into chosen folders")
        case .moveToFolder:
            LocalizedStringResource("Move To", table: "Shared", comment: "Name of a context menu function in the settings; moves items into chosen folders")
        case .makeExecutable:
            LocalizedStringResource("Make Executable (chmod +x)", table: "Shared", comment: "Name of a context menu function in the settings")
        case .removeExecutable:
            LocalizedStringResource("Make Not Executable (chmod -x)", table: "Shared", comment: "Name of a context menu function in the settings")
        case .ownerReadWrite:
            LocalizedStringResource("Owner: Read & Write", table: "Shared", comment: "Name of a context menu function in the settings that sets the owner’s permissions; use the terms of Finder’s Get Info window")
        case .ownerReadOnly:
            LocalizedStringResource("Owner: Read Only", table: "Shared", comment: "Name of a context menu function in the settings that sets the owner’s permissions; use the terms of Finder’s Get Info window")
        case .ownerNoAccess:
            LocalizedStringResource("Owner: No Access", table: "Shared", comment: "Name of a context menu function in the settings that sets the owner’s permissions; use the terms of Finder’s Get Info window")
        case .groupReadWrite:
            LocalizedStringResource("Group: Read & Write", table: "Shared", comment: "Name of a context menu function in the settings that sets the group’s permissions; use the terms of Finder’s Get Info window")
        case .groupReadOnly:
            LocalizedStringResource("Group: Read Only", table: "Shared", comment: "Name of a context menu function in the settings that sets the group’s permissions; use the terms of Finder’s Get Info window")
        case .groupNoAccess:
            LocalizedStringResource("Group: No Access", table: "Shared", comment: "Name of a context menu function in the settings that sets the group’s permissions; use the terms of Finder’s Get Info window")
        case .everyoneReadWrite:
            LocalizedStringResource("Everyone: Read & Write", table: "Shared", comment: "Name of a context menu function in the settings that sets the permissions of everyone else; use the terms of Finder’s Get Info window")
        case .everyoneReadOnly:
            LocalizedStringResource("Everyone: Read Only", table: "Shared", comment: "Name of a context menu function in the settings that sets the permissions of everyone else; use the terms of Finder’s Get Info window")
        case .everyoneNoAccess:
            LocalizedStringResource("Everyone: No Access", table: "Shared", comment: "Name of a context menu function in the settings that sets the permissions of everyone else; use the terms of Finder’s Get Info window")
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
        case .openWindowSideBySide: "rectangle.split.2x1"
        case .openWindowStacked: "rectangle.split.1x2"
        case .launchAsAdministrator: "lock.shield"
        case .newTextFile: "doc.text"
        case .newMarkdownFile: "doc.richtext"
        case .newShellScript: "terminal"
        case .newEmptyFile: "doc"
        case .makeSymbolicLink: "link.badge.plus"
        case .copyToFolder: "doc.on.doc"
        case .moveToFolder: "arrowshape.turn.up.right"
        case .makeExecutable: "play.circle"
        case .removeExecutable: "play.slash"
        case .ownerReadWrite: "person"
        case .ownerReadOnly: "person"
        case .ownerNoAccess: "person"
        case .groupReadWrite: "person.2"
        case .groupReadOnly: "person.2"
        case .groupNoAccess: "person.2"
        case .everyoneReadWrite: "person.3"
        case .everyoneReadOnly: "person.3"
        case .everyoneNoAccess: "person.3"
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
        case .copyToFolder:
            LocalizedStringResource("Into chosen folders and network shares", table: "Shared", comment: "Example of what the function does")
        case .moveToFolder:
            LocalizedStringResource("Into the same folders as “Copy To”", table: "Shared", comment: "Example of what the function does; use the name of the Copy To function")
        case .makeExecutable:
            LocalizedStringResource("chmod +x script.sh", table: "Shared", comment: "Example of a Terminal command; translate the file name")
        case .removeExecutable:
            LocalizedStringResource("chmod -x script.sh", table: "Shared", comment: "Example of a Terminal command; translate the file name")
        case .ownerReadWrite:
            LocalizedStringResource("rw- (folders: rwx)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .ownerReadOnly:
            LocalizedStringResource("r-- (folders: r-x)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .ownerNoAccess:
            LocalizedStringResource("---", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .groupReadWrite:
            LocalizedStringResource("rw- (folders: rwx)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .groupReadOnly:
            LocalizedStringResource("r-- (folders: r-x)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .groupNoAccess:
            LocalizedStringResource("---", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .everyoneReadWrite:
            LocalizedStringResource("rw- (folders: rwx)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .everyoneReadOnly:
            LocalizedStringResource("r-- (folders: r-x)", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .everyoneNoAccess:
            LocalizedStringResource("---", table: "Shared", comment: "Example of the read, write and execute permissions that a function sets; translate “folders”")
        case .openWindowSideBySide:
            LocalizedStringResource("Current window left, new window right", table: "Shared", comment: "Example of how the function arranges two Finder windows")
        case .openWindowStacked:
            LocalizedStringResource("Current window above, new window below", table: "Shared", comment: "Example of how the function arranges two Finder windows")
        case .launchAsAdministrator:
            LocalizedStringResource("sudo …/TextEdit.app/Contents/MacOS/TextEdit in Terminal", table: "Shared", comment: "Example of what the function runs; translate “in Terminal”")
        case .newTextFile:
            LocalizedStringResource("Untitled.txt", table: "Shared", comment: "Example of the name of a new text file; translate “Untitled” like TextEdit does")
        case .newMarkdownFile:
            LocalizedStringResource("Untitled.md", table: "Shared", comment: "Example of the name of a new Markdown file; translate “Untitled” like TextEdit does")
        case .newShellScript:
            LocalizedStringResource("Untitled.sh (executable)", table: "Shared", comment: "Example of the name of a new shell script; translate “Untitled” like TextEdit does")
        case .newEmptyFile:
            LocalizedStringResource("Untitled", table: "Shared", comment: "Example of the name of a new file without extension; translate “Untitled” like TextEdit does")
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
