import Foundation

extension URL {
    /// The path without a trailing slash, e.g. `/Users/name/Documents` also for the URL of a
    /// folder, which `path(percentEncoded:)` returns with a slash; `/` stays `/`.
    nonisolated var plainPath: String {
        let path = path(percentEncoded: false)
        return path != "/" && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
