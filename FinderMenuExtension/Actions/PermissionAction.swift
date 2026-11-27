import AppKit

/// The functions in the Owner, Group and Everyone submenus of Permissions, which set what that
/// class may do: Read & Write, Read Only or No Access, as in Finder's Get Info window. See
/// ``Permissions/mode(_:setting:for:isDirectory:)`` for what that means for files and folders.
///
/// The image shows the current state like a radio button, because Finder's copy of the menu
/// loses check marks: filled for the level that all selected items have. FinderMenuHelper
/// changes the permissions (see ``HelperAction``).
struct PermissionAction: HelperAction {
    let function: MenuFunction

    func isAvailable(for selection: FinderSelection) -> Bool {
        Self.canChangePermissions(of: selection)
    }

    func title(for selection: FinderSelection) -> String {
        switch function.permissionChange?.access {
        case .readWrite:
            String(localized: "Read & Write", comment: "Context menu item in the Owner, Group and Everyone submenus; use the terms of Finder’s Get Info window")
        case .readOnly:
            String(localized: "Read Only", comment: "Context menu item in the Owner, Group and Everyone submenus; use the terms of Finder’s Get Info window")
        case .noAccess, nil:
            String(localized: "No Access", comment: "Context menu item in the Owner, Group and Everyone submenus; use the terms of Finder’s Get Info window")
        }
    }

    func image(for selection: FinderSelection) -> NSImage? {
        NSImage(systemSymbolName: isCurrentLevel(of: selection) ? "largecircle.fill.circle" : "circle", accessibilityDescription: nil)
    }

    /// `true` if all selected items already have the level that this function sets.
    func isCurrentLevel(of selection: FinderSelection) -> Bool {
        guard let change = function.permissionChange, !selection.isEmpty else { return false }
        return selection.items.allSatisfy { item in
            item.permissions.flatMap { Permissions.access(in: $0, for: change.permissionClass, isDirectory: item.isDirectory) } == change.access
        }
    }

    /// `true` if the current user may change the permissions of all selected items: they exist,
    /// belong to the user and lie on a writable volume.
    static func canChangePermissions(of selection: FinderSelection) -> Bool {
        !selection.isEmpty
            && selection.items.allSatisfy { $0.permissions != nil && $0.isOwnedByCurrentUser && !$0.isOnReadOnlyVolume }
    }
}

/// “Make Executable (chmod +x)” and “Make Not Executable (chmod -x)” in the Permissions submenu.
/// Only offered for files, not for folders or packages, and only if it changes something: making
/// executable if the owner can't execute one of the files yet, the opposite if one of them has
/// an execute bit.
struct ExecutableAction: HelperAction {
    /// `.makeExecutable` or `.removeExecutable`.
    let function: MenuFunction

    func isAvailable(for selection: FinderSelection) -> Bool {
        guard PermissionAction.canChangePermissions(of: selection),
              selection.items.allSatisfy({ !$0.isDirectory })
        else { return false }
        return selection.items.contains { item in
            let permissions = item.permissions ?? 0
            return function == .makeExecutable ? permissions & 0o100 == 0 : permissions & 0o111 != 0
        }
    }

    func title(for selection: FinderSelection) -> String {
        if function == .makeExecutable {
            String(localized: "Make Executable (chmod +x)", comment: "Context menu item in the Permissions submenu")
        } else {
            String(localized: "Make Not Executable (chmod -x)", comment: "Context menu item in the Permissions submenu")
        }
    }
}
