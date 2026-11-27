import Foundation

/// Whom permissions apply to, as in the “Sharing & Permissions” section of Finder’s Get Info
/// window.
nonisolated enum PermissionClass: CaseIterable, Sendable {
    case owner
    case group
    case everyone

    /// The read bit of this class, e.g. `0o400` for the owner.
    var read: Int {
        switch self {
        case .owner: 0o400
        case .group: 0o040
        case .everyone: 0o004
        }
    }

    /// The write bit of this class, e.g. `0o200` for the owner.
    var write: Int { read >> 1 }

    /// The execute bit of this class, e.g. `0o100` for the owner.
    var execute: Int { read >> 2 }
}

/// What a class may do, in the terms of Finder’s Get Info window.
nonisolated enum AccessLevel: CaseIterable, Sendable {
    case readWrite
    case readOnly
    case noAccess
}

/// Calculates POSIX permissions for the functions in the Permissions submenu.
nonisolated enum Permissions {
    /// `mode` with the access of `permissionClass` set to `access`.
    ///
    /// Folders need the execute bit to be opened, so they get it along with read access, as in
    /// Finder. Files keep their execute bit unless they lose all access; “Make Executable”
    /// changes it. Other bits, such as setuid or the sticky bit, stay as they are.
    static func mode(_ mode: Int, setting access: AccessLevel, for permissionClass: PermissionClass, isDirectory: Bool) -> Int {
        let read = permissionClass.read, write = permissionClass.write, execute = permissionClass.execute
        switch access {
        case .readWrite:
            return mode | read | write | (isDirectory ? execute : 0)
        case .readOnly:
            return (mode | read | (isDirectory ? execute : 0)) & ~write
        case .noAccess:
            return mode & ~(read | write | execute)
        }
    }

    /// The access level of `permissionClass` in `mode`; `nil` if it matches none of the three,
    /// e.g. write-only, or a folder that can be read but not opened.
    static func access(in mode: Int, for permissionClass: PermissionClass, isDirectory: Bool) -> AccessLevel? {
        let canRead = mode & permissionClass.read != 0
        let canWrite = mode & permissionClass.write != 0
        let canExecute = mode & permissionClass.execute != 0
        switch (canRead, canWrite) {
        case (true, true): return !isDirectory || canExecute ? .readWrite : nil
        case (true, false): return !isDirectory || canExecute ? .readOnly : nil
        case (false, false): return canExecute ? nil : .noAccess
        case (false, true): return nil
        }
    }

    /// `mode` made executable like `chmod +x`: execute bits for everyone except those that the
    /// file mode creation mask `umask` excludes.
    static func makingExecutable(_ mode: Int, umask: Int) -> Int {
        mode | (0o111 & ~umask)
    }

    /// `mode` without execute bits, like `chmod -x`.
    static func removingExecutable(_ mode: Int) -> Int {
        mode & ~0o111
    }
}

extension MenuFunction {
    /// What the functions in the Owner, Group and Everyone submenus set; `nil` for all others.
    nonisolated var permissionChange: (permissionClass: PermissionClass, access: AccessLevel)? {
        switch self {
        case .ownerReadWrite: (.owner, .readWrite)
        case .ownerReadOnly: (.owner, .readOnly)
        case .ownerNoAccess: (.owner, .noAccess)
        case .groupReadWrite: (.group, .readWrite)
        case .groupReadOnly: (.group, .readOnly)
        case .groupNoAccess: (.group, .noAccess)
        case .everyoneReadWrite: (.everyone, .readWrite)
        case .everyoneReadOnly: (.everyone, .readOnly)
        case .everyoneNoAccess: (.everyone, .noAccess)
        default: nil
        }
    }
}
