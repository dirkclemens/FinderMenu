import Foundation

/// Changes permissions for the functions in the Permissions submenu.
enum PermissionChanges {
    /// Like `chmod +x`: execute bits for everyone except those that the umask excludes.
    static func makeExecutable(_ items: [URL]) throws {
        let mask = currentUmask()
        try change(items) { mode, _ in Permissions.makingExecutable(mode, umask: mask) }
    }

    /// Like `chmod -x`.
    static func removeExecutable(_ items: [URL]) throws {
        try change(items) { mode, _ in Permissions.removingExecutable(mode) }
    }

    /// Sets what `permissionClass` may do, see ``Permissions/mode(_:setting:for:isDirectory:)``.
    static func set(_ access: AccessLevel, for permissionClass: PermissionClass, on items: [URL]) throws {
        try change(items) { mode, isDirectory in
            Permissions.mode(mode, setting: access, for: permissionClass, isDirectory: isDirectory)
        }
    }

    /// Applies `newMode` to each item; for symbolic links, to the item they point to, like `chmod`.
    private static func change(_ items: [URL], to newMode: (_ mode: Int, _ isDirectory: Bool) -> Int) throws {
        for item in items {
            let path = item.resolvingSymlinksInPath().path(percentEncoded: false)
            let attributes = try FileManager.default.attributesOfItem(atPath: path)
            let mode = (attributes[.posixPermissions] as? Int) ?? 0
            let isDirectory = attributes[.type] as? FileAttributeType == .typeDirectory
            try FileManager.default.setAttributes([.posixPermissions: newMode(mode, isDirectory)], ofItemAtPath: path)
        }
    }

    /// The file mode creation mask of this process, usually `0o022`.
    private static func currentUmask() -> Int {
        let mask = umask(0)
        umask(mask)
        return Int(mask)
    }
}
