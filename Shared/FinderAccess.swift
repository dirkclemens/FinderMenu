import Foundation

/// Whether FinderMenuHelper may control Finder, which “New Window” needs to place its windows.
nonisolated enum FinderAccessStatus: String, Codable, Sendable {
    /// The user allowed it.
    case allowed
    /// The user declined, or switched it off in System Settings.
    case denied
    /// macOS hasn't asked yet. Until then, FinderMenu doesn't appear under Privacy & Security >
    /// Automation.
    case notAsked
    /// It couldn't be determined, e.g. because Finder wasn't running.
    case unknown
}

/// Lets the FinderMenu app ask FinderMenuHelper about its permission to control Finder.
///
/// The helper sends the Apple Events, but macOS counts them as FinderMenu.app's, which contains
/// it: the question, its reason (`NSAppleEventsUsageDescription`) and the entry under
/// Privacy & Security > Automation belong to the app. The app itself runs in the sandbox, which
/// doesn't let it send Apple Events to Finder, so the helper checks. The sandboxed app can't pass
/// arguments to the helper and can only write to the settings folder, so both exchange two small
/// files there: the app writes a ``Request`` and starts the helper; the helper takes the request,
/// checks the permission, asks the user if the request says so, and writes a ``Result``.
nonisolated struct FinderAccessExchange: Sendable {
    /// A check that the app asks for.
    struct Request: Codable, Equatable, Sendable {
        /// Whether macOS should ask the user if it hasn't yet. Otherwise the helper only looks.
        var asksUser: Bool

        /// When the app made the request. ``FinderAccessExchange`` drops requests that are too old,
        /// so that a helper started later for another reason doesn't ask unexpectedly.
        var created = Date()
    }

    /// What the helper found out.
    struct Result: Codable, Equatable, Sendable {
        var status: FinderAccessStatus
        var checked = Date()
    }

    let directory: URL

    /// `~/Library/Application Support/de.adcore.FinderMenu`, next to the settings
    static let shared = FinderAccessExchange(directory: SharedSettings.fileURL.deletingLastPathComponent())

    /// Requests older than this are dropped instead of run.
    static let maximumAge: TimeInterval = 60

    var requestURL: URL {
        directory.appending(path: "FinderAccessRequest.plist")
    }

    var resultURL: URL {
        directory.appending(path: "FinderAccess.plist")
    }

    /// Asks the helper for a check; the app starts the helper afterwards.
    func add(_ request: Request) throws {
        try write(request, to: requestURL)
    }

    /// Removes the request and returns it; `nil` if there is none, it can't be read or it is
    /// older than ``maximumAge``. Of several helpers running at the same time, only one gets it.
    func takeRequest(now: Date = Date()) -> Request? {
        let taken = requestURL.appendingPathExtension("taken-\(ProcessInfo.processInfo.processIdentifier)")
        guard rename(requestURL.path(percentEncoded: false), taken.path(percentEncoded: false)) == 0 else { return nil }
        defer { try? FileManager.default.removeItem(at: taken) }
        guard let data = try? Data(contentsOf: taken),
              let request = try? PropertyListDecoder().decode(Request.self, from: data),
              now.timeIntervalSince(request.created) <= Self.maximumAge
        else { return nil }
        return request
    }

    /// Saves what the helper found out.
    func save(_ result: Result) throws {
        try write(result, to: resultURL)
    }

    /// The last result of the helper; `nil` if it hasn't checked yet.
    func loadResult() -> Result? {
        guard let data = try? Data(contentsOf: resultURL) else { return nil }
        return try? PropertyListDecoder().decode(Result.self, from: data)
    }

    private func write(_ value: some Encodable, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .xml
        try encoder.encode(value).write(to: url, options: .atomic)
    }
}
