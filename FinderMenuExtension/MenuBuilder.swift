import AppKit
import FinderSync

/// Builds the menu that Finder shows for one right-click from ``MenuLayout/entries``.
struct MenuBuilder {
    let selection: FinderSelection
    let menuKind: FIMenuKind

    /// The extension method that Finder calls when the user chooses one of the functions.
    let action: Selector

    /// The settings that say which functions are switched off.
    let settings: SharedSettings

    /// The menu for the selection, or `nil` if no function appears.
    func makeMenu(from entries: [MenuEntry]) -> NSMenu? {
        let items = makeItems(from: entries)
        return items.isEmpty ? nil : NSMenu(items: items)
    }

    private func makeItems(from entries: [MenuEntry]) -> [NSMenuItem] {
        var items: [NSMenuItem] = []
        for entry in entries {
            switch entry {
            case .function(let function):
                let finderAction = function.action
                guard settings.isVisible(function), finderAction.isAvailable(for: selection) else { continue }
                let item = NSMenuItem(title: finderAction.title(for: selection), action: action, keyEquivalent: "")
                item.tag = MenuItemTag(function: function, menuKind: menuKind).rawValue
                item.image = finderAction.image(for: selection)
                    ?? NSImage(systemSymbolName: function.symbolName, accessibilityDescription: nil)
                items.append(item)

            case .submenu(let title, let symbolName, let entries):
                let subitems = makeItems(from: entries)
                guard !subitems.isEmpty else { continue }
                let item = NSMenuItem(title: String(localized: title), action: nil, keyEquivalent: "")
                item.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)
                item.submenu = NSMenu(items: subitems)
                items.append(item)

            case .separator:
                items.append(.separator())
            }
        }
        return withoutRedundantSeparators(items)
    }

    /// Drops separators at the start and end and separators that follow another separator.
    private func withoutRedundantSeparators(_ items: [NSMenuItem]) -> [NSMenuItem] {
        var result: [NSMenuItem] = []
        for item in items where !item.isSeparatorItem || result.last?.isSeparatorItem == false {
            result.append(item)
        }
        if result.last?.isSeparatorItem == true {
            result.removeLast()
        }
        return result
    }
}

private extension NSMenu {
    convenience init(items: [NSMenuItem]) {
        self.init(title: "")
        for item in items {
            addItem(item)
        }
    }
}

/// Identifies a menu item when Finder hands it back to ``FinderSyncExtension/runAction(_:)``.
///
/// Finder works with a serialized copy of the menu, in which only simple properties such as
/// title, image and tag survive; `representedObject` does not. The tag therefore encodes the
/// chosen function and the kind of menu. 0, the default tag, is never used.
struct MenuItemTag {
    let function: MenuFunction
    let menuKind: FIMenuKind

    /// `FIMenuKind` raw values are 0…3, so the last decimal digit holds the menu kind.
    private static let kindDigits = 10

    /// The function's position in `MenuFunction.allCases`, plus 1, followed by the menu kind.
    var rawValue: Int {
        // Every case is part of allCases.
        let index = MenuFunction.allCases.firstIndex(of: function)!
        return (index + 1) * Self.kindDigits + Int(menuKind.rawValue)
    }

    init(function: MenuFunction, menuKind: FIMenuKind) {
        self.function = function
        self.menuKind = menuKind
    }

    init?(rawValue: Int) {
        let index = rawValue / Self.kindDigits - 1
        guard MenuFunction.allCases.indices.contains(index),
              let menuKind = FIMenuKind(rawValue: UInt(rawValue % Self.kindDigits))
        else { return nil }
        self.init(function: MenuFunction.allCases[index], menuKind: menuKind)
    }
}
