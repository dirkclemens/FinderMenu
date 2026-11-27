import Foundation

/// Which functions FinderMenu adds to Finder's context menu, in which order and in which
/// submenus. The app shows its list of functions in the same order.
///
/// Functions that are switched off in the settings or not available for the selection, empty
/// submenus and superfluous separators are left out automatically.
/// `Docs/Funktionen-hinzufuegen.md` explains how to add functions and group them.
nonisolated enum MenuLayout {
    static let entries: [MenuEntry] = [
        .function(.openInTerminal),
        .function(.openOnGitHub),
        .submenu(
            LocalizedStringResource("New Window", table: "Shared", comment: "Context menu item that opens a submenu with ways to open the folder in a new Finder window"),
            symbolName: "macwindow.on.rectangle",
            entries: [
                .function(.openWindowSideBySide),
                .function(.openWindowStacked),
            ]
        ),
        .function(.launchAsAdministrator),
        .separator,
        .submenu(
            LocalizedStringResource("New File", table: "Shared", comment: "Context menu item that opens a submenu with kinds of files to create"),
            symbolName: "doc.badge.plus",
            entries: [
                .function(.newTextFile),
                .function(.newMarkdownFile),
                .function(.newShellScript),
                .function(.newEmptyFile),
            ]
        ),
        .function(.makeSymbolicLink),
        .function(.copyToFolder),
        .function(.moveToFolder),
        .submenu(
            LocalizedStringResource("Permissions", table: "Shared", comment: "Context menu item that opens a submenu with functions that change permissions"),
            symbolName: "lock",
            entries: [
                .function(.makeExecutable),
                .function(.removeExecutable),
                .separator,
                .submenu(
                    LocalizedStringResource("Owner", table: "Shared", comment: "Submenu of the permissions submenu that sets what the owner may do"),
                    symbolName: "person",
                    entries: [
                        .function(.ownerReadWrite),
                        .function(.ownerReadOnly),
                        .function(.ownerNoAccess),
                    ]
                ),
                .submenu(
                    LocalizedStringResource("Group", table: "Shared", comment: "Submenu of the permissions submenu that sets what the group may do"),
                    symbolName: "person.2",
                    entries: [
                        .function(.groupReadWrite),
                        .function(.groupReadOnly),
                        .function(.groupNoAccess),
                    ]
                ),
                .submenu(
                    LocalizedStringResource("Everyone", table: "Shared", comment: "Submenu of the permissions submenu that sets what everyone else may do"),
                    symbolName: "person.3",
                    entries: [
                        .function(.everyoneReadWrite),
                        .function(.everyoneReadOnly),
                        .function(.everyoneNoAccess),
                    ]
                ),
            ]
        ),
        .separator,
        .function(.copyPath),
        .function(.copyName),
        .submenu(
            LocalizedStringResource("More Copy Options", table: "Shared", comment: "Context menu item that opens a submenu with further copy functions"),
            symbolName: "ellipsis.circle",
            entries: [
                .function(.copyNameWithoutExtension),
                .separator,
                .function(.copyHomeRelativePath),
                .function(.copyTerminalPath),
                .function(.copyChangeDirectoryCommand),
                .separator,
                .function(.copyMarkdownLink),
            ]
        ),
    ]

    /// All functions in menu order.
    static var functions: [MenuFunction] {
        entries.flatMap(\.functions)
    }
}
