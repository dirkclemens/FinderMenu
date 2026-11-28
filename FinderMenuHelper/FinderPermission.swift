import CoreServices
import Foundation

/// Checks whether the helper may control Finder, for the FinderMenu app (see
/// ``FinderAccessExchange``), and lets macOS ask the user beforehand, so that the first
/// “New Window” doesn't have to.
enum FinderPermission {
    static let finderBundleIdentifier = "com.apple.finder"

    /// Runs the app's request, if there is one, and saves the result for the app.
    static func runRequest(from exchange: FinderAccessExchange = .shared) throws {
        guard let request = exchange.takeRequest() else { return }
        try exchange.save(FinderAccessExchange.Result(status: status(askingUser: request.asksUser)))
    }

    /// Whether the helper may send Apple Events to Finder. With `askingUser`, macOS asks the user
    /// if it hasn't yet and waits for the answer; that's also what puts FinderMenu under
    /// Privacy & Security > Automation. No Apple Event is sent.
    static func status(askingUser: Bool) -> FinderAccessStatus {
        let finder = NSAppleEventDescriptor(bundleIdentifier: finderBundleIdentifier)
        // The wildcards stand for any event, as a script would send.
        let result = AEDeterminePermissionToAutomateTarget(finder.aeDesc, typeWildCard, typeWildCard, askingUser)
        return status(for: result)
    }

    /// The status for a result of `AEDeterminePermissionToAutomateTarget`.
    static func status(for result: OSStatus) -> FinderAccessStatus {
        switch result {
        case noErr:
            .allowed
        case OSStatus(errAEEventNotPermitted):
            .denied
        case OSStatus(errAEEventWouldRequireUserConsent):
            .notAsked
        default:
            // E.g. procNotFound if Finder isn't running.
            .unknown
        }
    }
}
