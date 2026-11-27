import Foundation
import UniformTypeIdentifiers

/// The items a Finder context menu was opened for.
struct FinderSelection {
    let items: [FinderItem]

    init(urls: [URL]) {
        items = urls.map(FinderItem.init(url:))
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

    init(url: URL) {
        self.url = url
        // Only metadata is read here, which the sandbox allows everywhere.
        let values = try? url.resolvingSymlinksInPath()
            .resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .contentTypeKey])
        let isDirectory = values?.isDirectory ?? url.hasDirectoryPath
        isFolder = isDirectory && !(values?.isPackage ?? false)
        contentType = values?.contentType
            ?? (url.pathExtension.isEmpty ? nil : UTType(filenameExtension: url.pathExtension))
    }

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
