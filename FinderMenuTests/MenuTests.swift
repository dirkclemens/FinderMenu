import AppKit
import FinderSync
import Testing

@MainActor
@Suite("Menu layout and MenuBuilder")
struct MenuTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    // MARK: Layout

    @Test("The layout lists the functions in menu order")
    func layoutOrder() {
        #expect(MenuLayout.functions.map(\.rawValue) == [
            "openInTerminal", "openOnGitHub", "openWindowSideBySide", "openWindowStacked", "launchAsAdministrator",
            "newTextFile", "newMarkdownFile", "newShellScript", "newEmptyFile", "makeSymbolicLink", "copyToFolder",
            "moveToFolder", "makeExecutable", "removeExecutable", "ownerReadWrite", "ownerReadOnly", "ownerNoAccess",
            "groupReadWrite", "groupReadOnly", "groupNoAccess", "everyoneReadWrite", "everyoneReadOnly", "everyoneNoAccess",
            "copyPath", "copyName", "copyNameWithoutExtension", "copyHomeRelativePath", "copyTerminalPath",
            "copyChangeDirectoryCommand", "copyMarkdownLink",
        ])
    }

    @Test("Every function appears exactly once in the layout")
    func everyFunctionOnce() {
        #expect(MenuLayout.functions.map(\.rawValue).sorted() == MenuFunction.allCases.map(\.rawValue).sorted())
    }

    @Test("Every function has its action")
    func actions() {
        #expect(MenuFunction.allCases.map { String(describing: type(of: $0.action)) } == [
            "OpenInTerminalAction", "OpenOnGitHubAction", "NewWindowAction", "NewWindowAction", "LaunchAsAdministratorAction",
            "NewFileAction", "NewFileAction", "NewFileAction", "NewFileAction", "MakeSymbolicLinkAction", "TransferAction",
            "TransferAction", "ExecutableAction", "ExecutableAction", "PermissionAction", "PermissionAction", "PermissionAction",
            "PermissionAction", "PermissionAction", "PermissionAction", "PermissionAction", "PermissionAction", "PermissionAction",
            "CopyPathAction", "CopyNameAction", "CopyNameWithoutExtensionAction", "CopyHomeRelativePathAction",
            "CopyTerminalPathAction", "CopyChangeDirectoryCommandAction", "CopyMarkdownLinkAction",
        ])
    }

    @Test("Names and examples in the app's settings")
    func namesAndExamples() {
        #expect(MenuFunction.allCases.map { String(localized: $0.name) } == [
            "Open in Terminal", "Open on GitHub", "New Window Side by Side", "New Window One Above the Other",
            "Launch as Administrator", "New Text File", "New Markdown File", "New Shell Script", "New Empty File",
            "Make Symbolic Link", "Copy To", "Move To", "Make Executable (chmod +x)", "Make Not Executable (chmod -x)",
            "Owner: Read & Write", "Owner: Read Only", "Owner: No Access", "Group: Read & Write", "Group: Read Only",
            "Group: No Access", "Everyone: Read & Write", "Everyone: Read Only", "Everyone: No Access", "Copy Path",
            "Copy File Name", "Copy File Name Without Extension", "Copy Path with ~", "Copy Path for Terminal",
            "Copy “cd” Command", "Copy Markdown Link",
        ])
        #expect(MenuFunction.allCases.filter { $0.example == nil } == [.openInTerminal])
    }

    @Test("All SF Symbols of functions and submenus exist")
    func symbols() {
        func submenuSymbols(_ entries: [MenuEntry]) -> [String] {
            entries.flatMap { entry -> [String] in
                guard case .submenu(_, let symbolName, let entries) = entry else { return [] }
                return [symbolName] + submenuSymbols(entries)
            }
        }
        let symbols = MenuFunction.allCases.map(\.symbolName) + submenuSymbols(MenuLayout.entries)
        #expect(symbols.filter { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil } == [])
    }

    // MARK: Menus for selections

    @Test("Menu for a file in the home folder that doesn't exist")
    func fileInHomeFolder() {
        #expect(describe(buildMenu(for: select(items.homePDF))) == [
            "Copy Path", "Copy File Name",
            "More Copy Options > Copy File Name Without Extension | --- | Copy Path with ~ | Copy Path for Terminal | --- | Copy Markdown Link",
        ])
    }

    @Test("Menu for a folder outside the home folder")
    func folderOutsideHomeFolder() {
        #expect(describe(buildMenu(for: select(items.folder))) == [
            ExpectedMenu.openInTerminal, ExpectedMenu.newWindow, "---", ExpectedMenu.newFile, "Make Symbolic Link",
            ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.folderPermissions, "---", "Copy Path", "Copy Folder Name",
            "More Copy Options > Copy Path for Terminal | Copy “cd” Command | --- | Copy Markdown Link",
        ])
    }

    @Test("Menu for two images")
    func twoImages() {
        #expect(describe(buildMenu(for: select(items.jpeg, items.png))) == [
            "Make 2 Symbolic Links", ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.filePermissions, "---",
            "Copy 2 Paths", "Copy 2 File Names",
            "More Copy Options > Copy 2 File Names Without Extension | --- | Copy 2 Paths for Terminal | --- | Copy 2 Markdown Images",
        ])
    }

    @Test("Menu for a file without extension")
    func fileWithoutExtension() {
        #expect(describe(buildMenu(for: select(items.noExtension))) == [
            "Make Symbolic Link", ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.filePermissions, "---",
            "Copy Path", "Copy File Name", "More Copy Options > Copy Path for Terminal | --- | Copy Markdown Link",
        ])
    }

    @Test("Open in Terminal shows the terminal app's icon")
    func openInTerminalImage() {
        #expect(buildMenu(for: select(items.folder))?.items.first?.image != nil)
    }

    @Test("In every kind of menu, the tags name the shown function, and every item has an image")
    func tags() {
        let selections = [
            select(items.homePDF), select(items.folder), select(items.jpeg, items.png), select(items.noExtension),
            select(items.pdf, items.folder, items.package), select(items.symlink),
        ]
        for (number, selection) in selections.enumerated() {
            for kind in allMenuKinds {
                let context: Comment = "selection \(number), kind \(kind.rawValue)"
                let menuItems = allItems(of: buildMenu(for: selection, kind: kind))
                let actionItems = menuItems.filter { !$0.isSeparatorItem && $0.submenu == nil }
                #expect(!actionItems.isEmpty, context)
                for item in actionItems {
                    let tag = MenuItemTag(rawValue: item.tag)
                    #expect(tag?.menuKind == kind, context)
                    #expect(tag.flatMap { expectedTitle(of: $0, for: selection) } == item.title, context)
                    #expect(item.action == runAction, context)
                }
                #expect(Set(actionItems.map(\.tag)).count == actionItems.count, context)
                #expect(menuItems.filter { !$0.isSeparatorItem }.allSatisfy { $0.image != nil }, context)
                #expect(menuItems.filter { $0.submenu != nil }.allSatisfy { $0.action != runAction && $0.tag == 0 }, context)
            }
        }
    }

    /// The title of the menu item that `tag` stands for.
    private func expectedTitle(of tag: MenuItemTag, for selection: FinderSelection) -> String? {
        let action = tag.function.action
        guard let variant = tag.variant else {
            return action.title(for: selection)
        }
        return action.variants(for: selection)?.first { $0.index == variant }?.title
    }

    // MARK: Functions switched off in the app

    @Test("A function switched off is left out")
    func hiddenFunction() {
        var settings = SharedSettings()
        settings.setVisible(false, for: .copyName)
        #expect(describe(buildMenu(for: select(items.homePDF), settings: settings)) == [
            "Copy Path",
            "More Copy Options > Copy File Name Without Extension | --- | Copy Path with ~ | Copy Path for Terminal | --- | Copy Markdown Link",
        ])
    }

    @Test("Without the first function, the separator after it disappears too")
    func hiddenFirstFunction() {
        var settings = SharedSettings()
        settings.setVisible(false, for: .openInTerminal)
        #expect(describe(buildMenu(for: select(items.folder), settings: settings)) == [
            ExpectedMenu.newWindow, "---", ExpectedMenu.newFile, "Make Symbolic Link", ExpectedMenu.copyTo, ExpectedMenu.moveTo,
            ExpectedMenu.folderPermissions, "---", "Copy Path", "Copy Folder Name",
            "More Copy Options > Copy Path for Terminal | Copy “cd” Command | --- | Copy Markdown Link",
        ])
    }

    @Test("A submenu disappears when all its functions are switched off")
    func hiddenSubmenu() {
        var settings = SharedSettings()
        for function in [MenuFunction.copyNameWithoutExtension, .copyHomeRelativePath, .copyTerminalPath, .copyChangeDirectoryCommand, .copyMarkdownLink] {
            settings.setVisible(false, for: function)
        }
        #expect(describe(buildMenu(for: select(items.folder), settings: settings)) == [
            ExpectedMenu.openInTerminal, ExpectedMenu.newWindow, "---", ExpectedMenu.newFile, "Make Symbolic Link",
            ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.folderPermissions, "---", "Copy Path", "Copy Folder Name",
        ])
    }

    @Test("Everything switched off: no menu")
    func everythingHidden() {
        var settings = SharedSettings()
        MenuFunction.allCases.forEach { settings.setVisible(false, for: $0) }
        #expect(buildMenu(for: select(items.folder), settings: settings) == nil)
    }

    // MARK: Structure

    @Test("Separators are trimmed and empty submenus left out")
    func separatorsAndEmptySubmenus() {
        let messy: [MenuEntry] = [
            .separator, .function(.copyPath), .separator, .separator,
            // Neither function is available for a file, so the submenu stays empty.
            .submenu("Empty", symbolName: "folder", entries: [.function(.copyChangeDirectoryCommand), .separator, .function(.openInTerminal)]),
            .separator, .function(.copyName), .separator,
        ]
        #expect(describe(buildMenu(for: select(items.pdf), entries: messy)) == ["Copy Path", "---", "Copy File Name"])
        #expect(messy.flatMap(\.functions) == [.copyPath, .copyChangeDirectoryCommand, .openInTerminal, .copyName])
    }

    @Test("Nothing available: no menu")
    func nothingAvailable() {
        let entries: [MenuEntry] = [
            .function(.openInTerminal), .separator,
            .submenu("S", symbolName: "folder", entries: [.function(.copyChangeDirectoryCommand)]),
        ]
        #expect(buildMenu(for: select(items.pdf), entries: entries) == nil)
    }

    @Test("Nested submenus")
    func nestedSubmenus() {
        let nested: [MenuEntry] = [
            .submenu("Outer", symbolName: "folder", entries: [
                .function(.copyPath),
                .submenu("Inner", symbolName: "folder", entries: [.separator, .function(.copyName)]),
            ]),
        ]
        #expect(describe(buildMenu(for: select(items.pdf), entries: nested)) == ["Outer > Copy Path | Inner > Copy File Name"])
    }

    @Test("All functions in one submenu")
    func everythingInOneSubmenu() {
        let entries: [MenuEntry] = [.submenu("FinderMenu", symbolName: "contextualmenu.and.cursorarrow", entries: MenuLayout.entries)]
        let selection = select(items.homePDF)
        let menu = buildMenu(for: selection, entries: entries)
        #expect(describe(menu) == [
            "FinderMenu > Copy Path | Copy File Name | More Copy Options > Copy File Name Without Extension | --- | Copy Path with ~ | Copy Path for Terminal | --- | Copy Markdown Link",
        ])
        let actionItems = allItems(of: menu).filter { !$0.isSeparatorItem && $0.submenu == nil }
        #expect(actionItems.allSatisfy { MenuItemTag(rawValue: $0.tag)?.function.action.title(for: selection) == $0.title })
    }

    // MARK: Tags

    @Test("Tags round trip for every function and kind of menu")
    func tagRoundTrip() {
        for function in MenuFunction.allCases {
            for kind in allMenuKinds {
                let tag = MenuItemTag(function: function, menuKind: kind)
                let decoded = MenuItemTag(rawValue: tag.rawValue)
                #expect(tag.rawValue != 0)
                #expect(decoded?.function == function && decoded?.menuKind == kind && decoded?.variant == nil, "\(function) \(kind.rawValue)")
            }
        }
    }

    @Test("Tags round trip with variants", arguments: [nil, 0, 1, 41, 997, 998] as [Int?])
    func tagRoundTripWithVariant(variant: Int?) {
        let tag = MenuItemTag(function: .copyToFolder, menuKind: .contextualMenuForContainer, variant: variant)
        let decoded = MenuItemTag(rawValue: tag.rawValue)
        #expect(decoded?.function == .copyToFolder)
        #expect(decoded?.menuKind == .contextualMenuForContainer)
        #expect(decoded?.variant == variant)
    }

    @Test("Invalid tags")
    func invalidTags() {
        #expect(MenuItemTag(rawValue: 0) == nil)
        #expect(MenuItemTag(rawValue: (MenuFunction.allCases.count + 1) * MenuItemTag.variantSlots * 10) == nil)
        // A tag of the first scheme, without variants
        #expect(MenuItemTag(rawValue: 21) == nil)
        let withVariant = MenuItemTag(function: .copyPath, menuKind: .contextualMenuForItems, variant: 0)
        #expect(withVariant.rawValue != MenuItemTag(function: .copyPath, menuKind: .contextualMenuForItems).rawValue)
    }
}
