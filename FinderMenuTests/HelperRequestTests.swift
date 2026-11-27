import Foundation
import Testing

@Suite("Requests to FinderMenuHelper")
struct HelperRequestTests {
    let folder: TemporaryFolder

    init() throws {
        folder = try TemporaryFolder()
    }

    private func requestFiles(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
    }

    @Test("The queue hands out valid requests, oldest first, and drops the others")
    func queue() throws {
        let directory = folder.item("Queue/")
        let queue = HelperRequestQueue(directory: directory)
        let now = Date()
        try queue.add(HelperRequest(function: .openInTerminal, paths: ["/c"], created: now.addingTimeInterval(-(HelperRequestQueue.maximumAge + 5))))
        try queue.add(HelperRequest(function: .copyPath, paths: ["/a", "/a b/ä"], created: now.addingTimeInterval(-2)))
        try queue.add(HelperRequest(function: .copyName, paths: ["/b"], argument: "Ziel", created: now.addingTimeInterval(-1)))
        try folder.makeFile("Queue/0000000000001-broken.request", contents: "kein JSON")
        try folder.makeFile("Queue/0000000000002-unknown.request", contents: #"{"function":"removedFunction","paths":[],"created":0}"#)
        #expect(try requestFiles(in: directory).count == 5)

        let first = queue.takeNext(now: now)
        #expect(first?.function == .copyPath)
        #expect(first?.paths == ["/a", "/a b/ä"])
        let second = queue.takeNext(now: now)
        #expect(second?.function == .copyName)
        #expect(second?.argument == "Ziel")
        #expect(queue.takeNext(now: now) == nil)
        #expect(try requestFiles(in: directory) == [])
    }

    @Test("A request that another helper took is skipped")
    func takenRequest() throws {
        let directory = folder.item("Queue/")
        let queue = HelperRequestQueue(directory: directory)
        try queue.add(HelperRequest(function: .copyPath, paths: ["/x"]))
        let waiting = try #require(try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first)
        try FileManager.default.moveItem(at: waiting, to: waiting.appendingPathExtension("taken-99999"))
        #expect(queue.takeNext() == nil)
        #expect(HelperRequestQueue(directory: folder.item("NoQueue/")).takeNext() == nil)
    }

    @Test("Requests survive JSON")
    func json() throws {
        let request = HelperRequest(function: .copyMarkdownLink, paths: ["/p"], argument: "a")
        #expect(try JSONDecoder().decode(HelperRequest.self, from: JSONEncoder().encode(request)) == request)
    }

    @Test("The shared queue lies in the extension's container")
    func sharedQueue() {
        #expect(HelperRequestQueue.shared.directory.path(percentEncoded: false)
            == HomeDirectory.path + "/Library/Containers/de.adcore.FinderMenu.FinderMenuExtension/Data/Library/Application Support/Requests/")
    }

    @Test("The helper refuses functions that don't change files")
    func unsupportedFunction() {
        #expect(throws: HelperError.self) {
            try HelperOperations.run(HelperRequest(function: .copyPath, paths: []))
        }
        #expect(HelperError.unsupported(.copyPath).localizedDescription == "FinderMenuHelper can’t run “Copy Path”.")
    }
}
