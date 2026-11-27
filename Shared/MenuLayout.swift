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
        .separator,
        .function(.makeSymbolicLink),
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
