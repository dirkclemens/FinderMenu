import AppKit
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "HelperClient")

/// A function that changes files or folders. The extension must not do that itself (see
/// ``HelperRequest``), so ``perform(on:)`` passes the selection to FinderMenuHelper, which runs
/// the function outside the sandbox (`FinderMenuHelper/HelperOperations.swift`).
protocol HelperAction: FinderAction {
    /// The function that FinderMenuHelper runs.
    var function: MenuFunction { get }

    /// Additional input for the helper, e.g. a destination folder; `nil` by default.
    func argument(for selection: FinderSelection) -> String?

    /// `true` if the helper shows a window, e.g. to ask for a name, and should therefore come
    /// to the front when it starts; `false` by default.
    var activatesHelper: Bool { get }
}

extension HelperAction {
    func argument(for selection: FinderSelection) -> String? {
        nil
    }

    var activatesHelper: Bool {
        false
    }

    func perform(on selection: FinderSelection) {
        HelperClient.run(HelperRequest(function: function, paths: selection.items.map(\.path), argument: argument(for: selection)),
                         activates: activatesHelper)
    }
}

/// Hands requests to FinderMenuHelper.
enum HelperClient {
    /// Queues the request and starts the helper, which runs it. `activates` brings the helper to
    /// the front, for requests that show a window.
    static func run(_ request: HelperRequest, activates: Bool = false, queue: HelperRequestQueue = .shared) {
        do {
            try queue.add(request)
        } catch {
            logger.error("Could not queue \(request.function.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        // A new instance per request, so that a helper that is still busy doesn't delay it.
        configuration.createsNewApplicationInstance = true
        configuration.activates = activates
        configuration.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: helperURL, configuration: configuration) { _, error in
            if let error {
                logger.error("Could not start FinderMenuHelper: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// `FinderMenu.app/Contents/Helpers/FinderMenuHelper.app`. The extension itself is
    /// `FinderMenu.app/Contents/PlugIns/FinderMenuExtension.appex`.
    static var helperURL: URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appending(path: "Helpers/FinderMenuHelper.app", directoryHint: .isDirectory)
    }
}
