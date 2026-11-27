import Foundation

/// One entry in FinderMenu's part of the Finder context menu: a function, a submenu or a
/// separator. ``MenuLayout/entries`` arranges the entries. The Finder extension turns them into
/// the menu for the current selection; the app shows them as its list of functions.
nonisolated enum MenuEntry: Sendable {
    /// A menu item for the function. It is left out if the function is switched off in the
    /// settings or isn't available for the selection.
    case function(MenuFunction)

    /// A submenu that groups further entries under a title and an SF Symbol. It is left out
    /// if none of its functions appears.
    case submenu(LocalizedStringResource, symbolName: String, entries: [MenuEntry])

    /// A separator line. Separators at the start or end of a menu and repeated separators
    /// are left out.
    case separator

    /// The entry's functions in menu order, including those in nested submenus.
    var functions: [MenuFunction] {
        switch self {
        case .function(let function): [function]
        case .submenu(_, _, let entries): entries.flatMap(\.functions)
        case .separator: []
        }
    }
}
