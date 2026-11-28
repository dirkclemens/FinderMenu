import CoreServices
import Foundation
import Testing

@Suite("Permission to control Finder")
struct FinderAccessTests {
    let folder: TemporaryFolder
    let exchange: FinderAccessExchange

    /// Property lists keep dates to the second only.
    let now = Date(timeIntervalSinceReferenceDate: 816_000_000)

    init() throws {
        folder = try TemporaryFolder()
        exchange = FinderAccessExchange(directory: folder.item("Application Support/"))
    }

    @Test("The helper takes a request once")
    func request() throws {
        #expect(exchange.takeRequest() == nil)
        let request = FinderAccessExchange.Request(asksUser: true, created: now)
        try exchange.add(request)
        #expect(exchange.takeRequest(now: now.addingTimeInterval(FinderAccessExchange.maximumAge)) == request)
        #expect(exchange.takeRequest() == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: exchange.directory.path(percentEncoded: false)).isEmpty)
    }

    @Test("Old and unreadable requests are dropped")
    func droppedRequests() throws {
        let created = now
        try exchange.add(FinderAccessExchange.Request(asksUser: true, created: created))
        #expect(exchange.takeRequest(now: created.addingTimeInterval(FinderAccessExchange.maximumAge + 1)) == nil)
        try Data("kaputt".utf8).write(to: exchange.requestURL)
        #expect(exchange.takeRequest() == nil)
        #expect(!FileManager.default.fileExists(atPath: exchange.requestURL.path(percentEncoded: false)))
    }

    @Test("The app reads the helper's result")
    func result() throws {
        #expect(exchange.loadResult() == nil)
        let result = FinderAccessExchange.Result(status: .denied, checked: now)
        try exchange.save(result)
        #expect(exchange.loadResult() == result)
        try exchange.save(FinderAccessExchange.Result(status: .allowed))
        #expect(exchange.loadResult()?.status == .allowed)
    }

    @Test("Results of AEDeterminePermissionToAutomateTarget", arguments: [
        (OSStatus(noErr), FinderAccessStatus.allowed),
        (OSStatus(errAEEventNotPermitted), .denied),
        (OSStatus(errAEEventWouldRequireUserConsent), .notAsked),
        (OSStatus(procNotFound), .unknown),
    ])
    func status(result: OSStatus, status: FinderAccessStatus) {
        #expect(FinderPermission.status(for: result) == status)
    }

    /// macOS counts the helper's Apple Events as the app's. Without a reason in the app's
    /// Info.plist, it declines without asking, and FinderMenu never appears under Automation.
    @Test("The app, not just the helper, gives a reason for controlling Finder, also in German")
    func usageDescription() throws {
        let sourceRoot = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let project = try JSONSerialization.jsonObject(
            with: Data(contentsOf: sourceRoot.appending(path: "FinderMenu.xcodeproj/project.xcproj")), options: .json5Allowed)
        let targets = try #require((project as? [String: Any])?["targets"] as? [[String: Any]])
        for name in ["FinderMenu", "FinderMenuHelper"] {
            let target = try #require(targets.first { $0["name"] as? String == name }, "\(name)")
            let settings = target["build-settings"] as? [String: Any]
            #expect(settings?["INFOPLIST_KEY_NSAppleEventsUsageDescription"] as? String == "FinderMenu arranges Finder windows side by side or one above the other.", "\(name)")

            let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: sourceRoot.appending(path: "\(name)/InfoPlist.xcstrings")))
            let german = ((((((catalog as? [String: Any])?["strings"] as? [String: Any])?["NSAppleEventsUsageDescription"] as? [String: Any])?["localizations"] as? [String: Any])?["de"] as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
            #expect(german == "FinderMenu ordnet Finder-Fenster nebeneinander oder übereinander an.", "\(name)")
        }
    }

    @Test("Without a request the helper saves nothing; a check without asking saves a result")
    func runRequest() throws {
        try FinderPermission.runRequest(from: exchange)
        #expect(exchange.loadResult() == nil)
        // Only looks, so macOS asks nobody.
        try exchange.add(FinderAccessExchange.Request(asksUser: false))
        try FinderPermission.runRequest(from: exchange)
        #expect(exchange.loadResult() != nil)
        #expect(exchange.takeRequest() == nil)
    }
}
