import Foundation

/// The user's real home folder, e.g. `/Users/name`.
///
/// Inside the sandbox, `FileManager.default.homeDirectoryForCurrentUser`, `NSHomeDirectory()`
/// and `NSString.abbreviatingWithTildeInPath` refer to the sandbox container
/// (`~/Library/Containers/<bundle ID>/Data`) instead, so they can't be used to recognize paths
/// in the home folder or to build paths outside the container.
nonisolated enum HomeDirectory {
    static let path: String = {
        if let entry = getpwuid(getuid()), let directory = entry.pointee.pw_dir {
            return String(cString: directory)
        }
        return "/Users/\(NSUserName())"
    }()

    /// Whether `path` is the home folder or lies inside it.
    static func contains(_ path: String, home: String = HomeDirectory.path) -> Bool {
        path == home || path.hasPrefix(home + "/")
    }

    /// Replaces the home folder at the start of `path` with `~`, e.g. `~/Documents/Report.pdf`.
    /// Paths outside the home folder are returned unchanged.
    static func abbreviate(_ path: String, home: String = HomeDirectory.path) -> String {
        guard contains(path, home: home) else { return path }
        return "~" + path.dropFirst(home.count)
    }
}
