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
                item.image = finderAction.image(for: selection)
                    ?? NSImage(systemSymbolName: function.symbolName, accessibilityDescription: nil)
                if let variants = finderAction.variants(for: selection) {
                    // One item per variant in a submenu; the item that opens it runs nothing itself.
                    guard variants.contains(where: { !$0.isSeparator }) else { continue }
                    item.action = nil
                    item.submenu = NSMenu(items: withoutRedundantSeparators(variants.map { variant in
                        if variant.isSeparator {
                            return .separator()
                        }
                        let subitem = NSMenuItem(title: variant.title, action: action, keyEquivalent: "")
                        subitem.tag = MenuItemTag(function: function, menuKind: menuKind, variant: variant.index).rawValue
                        subitem.image = variant.image
                        return subitem
                    }))
                } else {
                    item.tag = MenuItemTag(function: function, menuKind: menuKind).rawValue
                }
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
/// chosen function, its variant (see ``FinderAction/variants(for:)``) and the kind of menu:
/// `((position in MenuFunction.allCases + 1) × 1000 + variant + 1) × 10 + FIMenuKind`, with 0
/// for “no variant”. 0, the default tag, is never used.
struct MenuItemTag {
    let function: MenuFunction
    let menuKind: FIMenuKind

    /// The chosen variant of a function with several menu items; `nil` for all others.
    let variant: Int?

    /// `FIMenuKind` raw values are 0…3, so the last decimal digit holds the menu kind.
    private static let kindDigits = 10

    /// Room for “no variant” and the variants 0…998.
    static let variantSlots = 1000

    var rawValue: Int {
        // Every case is part of allCases.
        let index = MenuFunction.allCases.firstIndex(of: function)!
        let variantPart = variant.map { $0 + 1 } ?? 0
        return ((index + 1) * Self.variantSlots + variantPart) * Self.kindDigits + Int(menuKind.rawValue)
    }

    init(function: MenuFunction, menuKind: FIMenuKind, variant: Int? = nil) {
        precondition(variant.map { (0..<Self.variantSlots - 1).contains($0) } ?? true, "Variants are 0…998")
        self.function = function
        self.menuKind = menuKind
        self.variant = variant
    }

    init?(rawValue: Int) {
        let rest = rawValue / Self.kindDigits
        let index = rest / Self.variantSlots - 1
        let variantPart = rest % Self.variantSlots
        guard rawValue > 0, MenuFunction.allCases.indices.contains(index),
              let menuKind = FIMenuKind(rawValue: UInt(rawValue % Self.kindDigits))
        else { return nil }
        self.init(function: MenuFunction.allCases[index], menuKind: menuKind, variant: variantPart == 0 ? nil : variantPart - 1)
    }
}
