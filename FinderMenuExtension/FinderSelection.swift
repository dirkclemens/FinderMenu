import Foundation
import UniformTypeIdentifiers

/// The items a Finder context menu was opened for.
struct FinderSelection {
    let items: [FinderItem]

    /// `true` if the menu belongs to a folder rather than to selected items: the folder of a
    /// Finder window whose background was right-clicked, or a folder in the sidebar.
    let isTargetedFolder: Bool

    init(urls: [URL], isTargetedFolder: Bool = false) {
        items = urls.map(FinderItem.init(url:))
        self.isTargetedFolder = isTargetedFolder
    }

    var count: Int { items.count }
    var isEmpty: Bool { items.isEmpty }

    /// The selected item if exactly one is selected, otherwise `nil`.
    var singleItem: FinderItem? {
        items.count == 1 ? items[0] : nil
    }

    /// `true` if at least one of the items is a folder.
    var containsFolders: Bool {
        items.contains(where: \.isFolder)
    }

    /// `true` if all items are folders.
    var containsOnlyFolders: Bool {
        !isEmpty && items.allSatisfy(\.isFolder)
    }

    /// `true` if all items are files. Packages such as apps count as files.
    var containsOnlyFiles: Bool {
        !isEmpty && !containsFolders
    }

    /// `true` if all items are of the given type or a subtype of it, e.g. `allConform(to: .image)`.
    func allConform(to type: UTType) -> Bool {
        !isEmpty && items.allSatisfy { $0.conforms(to: type) }
    }
}

/// A file or folder that is part of a ``FinderSelection``.
struct FinderItem {
    /// The item's location as Finder reports it.
    let url: URL

    /// `true` for folders and symbolic links to folders. Packages such as apps count as
    /// files, just like in Finder.
    let isFolder: Bool

    /// The item's type, e.g. `.pdf`, `.jpeg` or `.folder`; `nil` if it can't be determined.
    /// For symbolic links, this is the type of the item they point to.
    let contentType: UTType?

    /// `false` if the item doesn't exist, or if it is a symbolic link whose target doesn't exist.
    let exists: Bool

    /// `true` if the item lies on a volume that is mounted read-only, such as the system volume
    /// or a disk image.
    let isOnReadOnlyVolume: Bool

    /// `true` for folders and packages such as apps, which are folders on disk; unlike
    /// ``isFolder``, which follows Finder and counts packages as files.
    let isDirectory: Bool

    /// The POSIX permissions such as `0o644`, including setuid, setgid and sticky bit; `nil` if
    /// the item doesn't exist. For symbolic links, those of the item they point to.
    let permissions: Int?

    /// `true` if the item belongs to the current user, who may therefore change its permissions.
    let isOwnedByCurrentUser: Bool

    /// `true` if the current user may change the item, or create items in it if it is a folder,
    /// judging by owner, group and POSIX permissions. Access control lists aren't considered.
    /// `access(2)` can't tell, because the sandbox makes it refuse writing anyway.
    let isWritable: Bool

    init(url: URL) {
        self.url = url
        // Only metadata is read here, which the sandbox allows everywhere.
        let resolved = url.resolvingSymlinksInPath()
        let values = try? resolved.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .contentTypeKey])
        exists = values != nil
        // `volumeIsReadOnlyKey` reports the system volume as writable; the mount flags don't.
        var fileSystem = statfs()
        isOnReadOnlyVolume = statfs(resolved.path(percentEncoded: false), &fileSystem) == 0
            && fileSystem.f_flags & UInt32(MNT_RDONLY) != 0
        var status = stat()
        let hasStatus = stat(resolved.path(percentEncoded: false), &status) == 0
        permissions = hasStatus ? Int(status.st_mode) & 0o7777 : nil
        isOwnedByCurrentUser = hasStatus && status.st_uid == getuid()
        if !hasStatus {
            isWritable = false
        } else if status.st_uid == getuid() {
            isWritable = status.st_mode & 0o200 != 0
        } else if Self.groupIDs.contains(status.st_gid) {
            isWritable = status.st_mode & 0o020 != 0
        } else {
            isWritable = status.st_mode & 0o002 != 0
        }
        isDirectory = values?.isDirectory ?? url.hasDirectoryPath
        isFolder = isDirectory && !(values?.isPackage ?? false)
        contentType = values?.contentType
            ?? (url.pathExtension.isEmpty ? nil : UTType(filenameExtension: url.pathExtension))
    }

    /// The groups of the current user, for ``isWritable``.
    private static let groupIDs: Set<gid_t> = {
        var groups = [gid_t](repeating: 0, count: Int(NGROUPS_MAX))
        let count = getgroups(Int32(groups.count), &groups)
        return Set(groups.prefix(Int(max(count, 0))))
    }()

    /// The full path, e.g. `/Users/name/Documents/Report.pdf`. Folders have no trailing slash.
    var path: String {
        let path = url.path(percentEncoded: false)
        return path != "/" && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    /// The name including its extension, e.g. `Report.pdf`.
    var name: String {
        url.lastPathComponent
    }

    /// The name without its extension, e.g. `Report` for `Report.pdf` or `archive.tar` for
    /// `archive.tar.gz`. Names without an extension, such as `README` or `.gitignore`, stay
    /// unchanged.
    var nameWithoutExtension: String {
        let name = url.deletingPathExtension().lastPathComponent
        return name.isEmpty ? self.name : name
    }

    /// Whether the item is of the given type or a subtype of it, e.g. `conforms(to: .image)`.
    func conforms(to type: UTType) -> Bool {
        contentType?.conforms(to: type) ?? false
    }
}
