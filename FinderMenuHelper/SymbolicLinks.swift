import Foundation

/// Creates the links of "Make Symbolic Link".
enum SymbolicLinks {
    /// Creates a symbolic link next to each item and returns the links.
    ///
    /// A link is named after its item, e.g. `Report.pdf symlink` (German: `Bericht.pdf Symlink`),
    /// with a number if that name is taken. It points to the item by its name alone, so it keeps
    /// working when the folder is moved or renamed.
    static func make(for items: [URL]) throws -> [URL] {
        try items.map { item in
            let name = item.lastPathComponent
            let link = FileNames.freeURL(
                in: item.deletingLastPathComponent(),
                name: String(localized: "\(name) symlink", comment: "Name of a new symbolic link; the placeholder is the name of the item it points to"))
            try FileManager.default.createSymbolicLink(atPath: link.path(percentEncoded: false), withDestinationPath: name)
            return link
        }
    }
}
