import Foundation

/// Names for new files and folders that don't collide with existing ones.
enum FileNames {
    /// A free location in `folder` for a new item called `name`, plus `pathExtension` if given.
    /// Taken names get a number the way Finder numbers them, e.g. `Untitled 2.txt` if
    /// `Untitled.txt` exists.
    static func freeURL(in folder: URL, name: String, pathExtension: String? = nil) -> URL {
        var number = 1
        while true {
            let numbered = number == 1 ? name : "\(name) \(number)"
            let url = folder.appending(path: pathExtension.map { "\(numbered).\($0)" } ?? numbered)
            if !exists(url) {
                return url
            }
            number += 1
        }
    }

    /// Like `FileManager.fileExists(atPath:)`, but also `true` for a symbolic link whose target
    /// is gone, because its name is taken all the same.
    static func exists(_ url: URL) -> Bool {
        var status = stat()
        return lstat(url.path(percentEncoded: false), &status) == 0
    }
}
