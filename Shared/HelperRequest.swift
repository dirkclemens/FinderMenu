import Foundation
import os

/// A job for FinderMenuHelper: run a function for some files or folders.
///
/// The Finder extension has to run in the App Sandbox, and macOS marks every file that a
/// sandboxed process creates or changes, even by renaming it or changing its permissions, with
/// a quarantine attribute that the process can't remove. Terminal refuses to run such a script
/// ("operation not permitted"), and Gatekeeper blocks such an app. Functions that change files
/// therefore don't do so in the extension: it puts a request into ``HelperRequestQueue`` and
/// starts FinderMenuHelper, which runs outside the sandbox.
nonisolated struct HelperRequest: Codable, Equatable, Sendable {
    /// The function to run.
    let function: MenuFunction

    /// The paths of the selected files and folders.
    let paths: [String]

    /// Additional input of the function, e.g. a destination folder; `nil` if it needs none.
    var argument: String?

    /// When the extension made the request. ``HelperRequestQueue`` drops requests that are too
    /// old.
    var created = Date()
}

/// Passes requests from the Finder extension to FinderMenuHelper through files in a folder of
/// the extension's container, where the sandboxed extension may write.
///
/// The extension adds one file per request and starts the helper. A helper takes the files
/// oldest first and renames each one before it runs it, so that a request runs only once even
/// if several helpers run at the same time.
nonisolated struct HelperRequestQueue: Sendable {
    let directory: URL

    /// `~/Library/Containers/de.adcore.FinderMenu.FinderMenuExtension/Data/Library/Application Support/Requests`
    static let shared = HelperRequestQueue(directory: URL(filePath: HomeDirectory.path).appending(
        path: "Library/Containers/de.adcore.FinderMenu.FinderMenuExtension/Data/Library/Application Support/Requests",
        directoryHint: .isDirectory))

    /// Requests older than this are dropped instead of run, e.g. if the helper couldn't start
    /// for a while.
    static let maximumAge: TimeInterval = 60

    private static let fileExtension = "request"
    private static let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "HelperRequestQueue")

    /// Adds a request for the helper.
    func add(_ request: HelperRequest) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // The time in the name sorts the files in the order of the requests.
        let milliseconds = Int64(request.created.timeIntervalSince1970 * 1000)
        let file = directory.appending(path: "\(milliseconds)-\(UUID().uuidString).\(Self.fileExtension)")
        try JSONEncoder().encode(request).write(to: file, options: .atomic)
    }

    /// Removes the oldest request from the queue and returns it; `nil` if there is none.
    /// Requests that can't be read or are older than ``maximumAge`` are dropped.
    func takeNext(now: Date = Date()) -> HelperRequest? {
        let files = ((try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == Self.fileExtension }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for file in files {
            // Only one helper manages to rename a file; the others leave it alone.
            let taken = file.appendingPathExtension("taken-\(ProcessInfo.processInfo.processIdentifier)")
            guard rename(file.path(percentEncoded: false), taken.path(percentEncoded: false)) == 0 else { continue }
            let data = try? Data(contentsOf: taken)
            try? FileManager.default.removeItem(at: taken)

            guard let data, let request = try? JSONDecoder().decode(HelperRequest.self, from: data) else {
                Self.logger.error("Dropped the unreadable request \(file.lastPathComponent, privacy: .public)")
                continue
            }
            guard now.timeIntervalSince(request.created) <= Self.maximumAge else {
                Self.logger.error("Dropped the outdated request for \(request.function.rawValue, privacy: .public)")
                continue
            }
            return request
        }
        return nil
    }
}
