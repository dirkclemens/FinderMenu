import Foundation

/// A new folder for the files of one test. It is deleted when the object goes away.
///
/// The path is canonical, e.g. `/private/var/folders/…` instead of `/var/folders/…`. Paths that
/// the code under test resolves therefore stay comparable with the ones a test builds.
final class TemporaryFolder {
    let url: URL

    init() throws {
        let temporary = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        guard let resolved = realpath(temporary, nil) else {
            throw CocoaError(.fileNoSuchFile)
        }
        defer { free(resolved) }
        url = URL(filePath: String(cString: resolved), directoryHint: .isDirectory)
            .appending(path: "FinderMenuTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }

    deinit {
        let fileManager = FileManager.default
        if (try? fileManager.removeItem(at: url)) != nil || !fileManager.fileExists(atPath: path) {
            return
        }
        // A test took away write permissions; give them back so that everything can be deleted.
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
        let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        while let item = enumerator?.nextObject() as? URL {
            let values = try? item.resourceValues(forKeys: keys)
            if values?.isDirectory == true, values?.isSymbolicLink != true {
                try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: item.path(percentEncoded: false))
            }
        }
        try? fileManager.removeItem(at: url)
    }

    /// The folder's path without a slash at the end.
    var path: String {
        url.plainPath
    }

    /// The item at `path` in this folder. As in Finder, a slash at the end marks a folder.
    func item(_ path: String) -> URL {
        url.appending(path: path)
    }

    /// Creates the folder at `path`, including missing parent folders, and returns it with a
    /// slash at the end.
    @discardableResult
    func makeFolder(_ path: String, permissions: Int = 0o755) throws -> URL {
        let folder = url.appending(path: path, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: folder.path(percentEncoded: false))
        return folder
    }

    /// Creates the file at `path`, and its folder if needed, and returns it.
    ///
    /// The permissions are set explicitly, so they don't depend on the umask.
    @discardableResult
    func makeFile(_ path: String, contents: String = "", permissions: Int = 0o644) throws -> URL {
        let file = url.appending(path: path, directoryHint: .notDirectory)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: file.path(percentEncoded: false))
        return file
    }

    /// Creates a symbolic link at `path` that points to `destination`, which may be relative.
    @discardableResult
    func makeLink(_ path: String, to destination: String) throws -> URL {
        let link = url.appending(path: path, directoryHint: .notDirectory)
        try FileManager.default.createSymbolicLink(atPath: link.path(percentEncoded: false), withDestinationPath: destination)
        return link
    }
}
