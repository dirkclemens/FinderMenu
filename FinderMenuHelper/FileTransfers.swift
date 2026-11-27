import Foundation

/// Copies and moves items for “Copy To” and “Move To”.
enum FileTransfers {
    /// Copies or moves the items into `destination`, connecting its network share if needed, and
    /// reports what it does to `progress`. Stops after the current item when `progress` is
    /// cancelled. Returns where the items are now.
    static func transfer(_ items: [URL], to destination: DestinationFolder, moving: Bool, progress: OperationProgress) throws -> [URL] {
        if destination.isOnNetworkShare, !FileManager.default.fileExists(atPath: destination.path) {
            let server = destination.shareURL.flatMap(URL.init(string:))?.host() ?? destination.name
            progress.report(String(localized: "Connecting to “\(server)”…", comment: "Progress message while a network share is connected; the placeholder is a server name"))
        }
        let folder = try Destinations.resolve(destination)
        return try transfer(items, into: folder, moving: moving) { index in
            progress.report(message(moving: moving, item: items[index], index: index, count: items.count, folder: folder))
            return !progress.isCancelled
        }
    }

    /// Copies or moves each item into `folder` and returns where the items are now.
    /// `beforeEach` gets the index of the next item and returns `false` to stop. Names that are
    /// taken get a number. Items that are moved into the folder they are already in stay where
    /// they are.
    static func transfer(_ items: [URL], into folder: URL, moving: Bool, beforeEach: (Int) -> Bool = { _ in true }) throws -> [URL] {
        var results: [URL] = []
        for (index, item) in items.enumerated() {
            guard beforeEach(index) else { break }
            try checkNotInside(folder, item, moving: moving)
            if moving, isSameFolder(item.deletingLastPathComponent(), folder) {
                results.append(item)
                continue
            }
            let target = freeTarget(for: item, in: folder)
            if moving {
                // Across volumes, FileManager copies first and removes the item only afterwards.
                try FileManager.default.moveItem(at: item, to: target)
            } else {
                try FileManager.default.copyItem(at: item, to: target)
            }
            results.append(target)
        }
        return results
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

    /// Refuses to copy or move a folder into itself or one of its subfolders.
    static func checkNotInside(_ folder: URL, _ item: URL, moving: Bool) throws {
        let folderPath = folder.resolvingSymlinksInPath().plainPath + "/"
        let itemPath = item.resolvingSymlinksInPath().plainPath + "/"
        if folderPath.hasPrefix(itemPath) {
            throw moving ? TransferError.movedIntoItself(item.lastPathComponent) : TransferError.intoItself(item.lastPathComponent)
        }
    }

    private static func isSameFolder(_ first: URL, _ second: URL) -> Bool {
        first.resolvingSymlinksInPath().plainPath == second.resolvingSymlinksInPath().plainPath
    }

    private static func message(moving: Bool, item: URL, index: Int, count: Int, folder: URL) -> String {
        let folderName = folder.lastPathComponent
        switch (moving, count) {
        case (false, 1):
            return String(localized: "Copying “\(item.lastPathComponent)” to “\(folderName)”…", comment: "Progress message; the placeholders are an item and a folder name")
        case (false, _):
            return String(localized: "Copying \(index + 1) of \(count) to “\(folderName)”…", comment: "Progress message; the placeholders count the items and name the folder")
        case (true, 1):
            return String(localized: "Moving “\(item.lastPathComponent)” to “\(folderName)”…", comment: "Progress message; the placeholders are an item and a folder name")
        case (true, _):
            return String(localized: "Moving \(index + 1) of \(count) to “\(folderName)”…", comment: "Progress message; the placeholders count the items and name the folder")
        }
    }
}
