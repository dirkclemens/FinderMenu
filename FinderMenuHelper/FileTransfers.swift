import Foundation

/// Copies items for “Copy To”.
enum FileTransfers {
    /// Copies the items into `destination`, connecting its network share if needed, and reports
    /// what it does to `progress`. Stops after the current item when `progress` is cancelled.
    /// Returns the copies.
    static func copy(_ items: [URL], to destination: DestinationFolder, progress: OperationProgress) throws -> [URL] {
        if destination.isOnNetworkShare, !FileManager.default.fileExists(atPath: destination.path) {
            let server = destination.shareURL.flatMap(URL.init(string:))?.host() ?? destination.name
            progress.report(String(localized: "Connecting to “\(server)”…", comment: "Progress message while a network share is connected; the placeholder is a server name"))
        }
        let folder = try Destinations.resolve(destination)
        return try copy(items, into: folder) { index in
            if items.count == 1 {
                progress.report(String(localized: "Copying “\(items[index].lastPathComponent)” to “\(folder.lastPathComponent)”…", comment: "Progress message; the placeholders are an item and a folder name"))
            } else {
                progress.report(String(localized: "Copying \(index + 1) of \(items.count) to “\(folder.lastPathComponent)”…", comment: "Progress message; the placeholders count the items and name the folder"))
            }
            return !progress.isCancelled
        }
    }

    /// Copies each item into `folder` and returns the copies. `beforeEach` gets the index of the
    /// next item and returns `false` to stop. Names that are taken get a number.
    static func copy(_ items: [URL], into folder: URL, beforeEach: (Int) -> Bool = { _ in true }) throws -> [URL] {
        var copies: [URL] = []
        for (index, item) in items.enumerated() {
            guard beforeEach(index) else { break }
            try checkNotInside(folder, item)
            let target = freeTarget(for: item, in: folder)
            try FileManager.default.copyItem(at: item, to: target)
            copies.append(target)
        }
        return copies
    }

    /// The location for `item` in `folder` that doesn't overwrite anything: the item's own name,
    /// or numbered like “Keep Both” in Finder, e.g. `Report 2.pdf` or `Folder 2`.
    static func freeTarget(for item: URL, in folder: URL) -> URL {
        let name = item.lastPathComponent
        let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        let isPlainFolder = values?.isDirectory == true && values?.isPackage != true
        let pathExtension = isPlainFolder ? "" : (name as NSString).pathExtension
        let baseName = pathExtension.isEmpty ? name : (name as NSString).deletingPathExtension
        return FileNames.freeURL(in: folder, name: baseName, pathExtension: pathExtension.isEmpty ? nil : pathExtension)
    }

    /// Refuses to copy a folder into itself or one of its subfolders.
    static func checkNotInside(_ folder: URL, _ item: URL) throws {
        let folderPath = folder.resolvingSymlinksInPath().plainPath + "/"
        let itemPath = item.resolvingSymlinksInPath().plainPath + "/"
        if folderPath.hasPrefix(itemPath) {
            throw TransferError.intoItself(item.lastPathComponent)
        }
    }
}
