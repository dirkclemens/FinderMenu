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
