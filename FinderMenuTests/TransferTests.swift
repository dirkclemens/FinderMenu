import AppKit
import Testing

/// Destination folders as in the app's settings: two folders named “Ziel”, a folder that
/// doesn't exist and one on a network share that isn't connected.
final class SampleDestinations {
    let items: SampleItems
    let ziel: URL
    let otherZiel: URL
    let destinations: [DestinationFolder]
    let settingsFile: URL

    init() throws {
        items = try SampleItems()
        ziel = try items.root.makeFolder("Transfer/Ziel")
        otherZiel = try items.root.makeFolder("Transfer/Andere/Ziel")
        destinations = [
            DestinationFolder(folder: ziel),
            DestinationFolder(folder: otherZiel),
            DestinationFolder(path: items.root.item("Transfer/Weg").plainPath),
            DestinationFolder(path: "/Volumes/GibtsNicht/Projekte", shareURL: "smb://nas.local/GibtsNicht", pathInShare: "Projekte"),
        ]
        settingsFile = items.root.item("Transfer/Settings.plist")
        try SharedSettings(destinationFolders: destinations).save(to: settingsFile)
    }

    /// `Transfer/Quellen` with a file, a folder with contents, a folder with a dot in its name
    /// and a package.
    func makeSources() throws -> [URL] {
        try items.root.makeFile("Transfer/Quellen/Bericht.pdf", contents: "Bericht")
        try items.root.makeFile("Transfer/Quellen/Ordner/Inhalt/datei.txt", contents: "inhalt")
        try items.root.makeFolder("Transfer/Quellen/my.folder")
        try items.root.makeFolder("Transfer/Quellen/Test.app/Contents")
        return ["Bericht.pdf", "Ordner", "my.folder", "Test.app"].map { items.root.item("Transfer/Quellen/\($0)") }
    }
}

@Suite("Copy To and Move To")
struct TransferTests {
    let sample: SampleDestinations

    init() throws {
        sample = try SampleDestinations()
    }

    private var items: SampleItems {
        sample.items
    }

    // MARK: Destination folders

    @Test("The settings keep the destination folders")
    func settings() {
        #expect(SharedSettings.load(from: sample.settingsFile).destinations == sample.destinations)
        #expect(SharedSettings().destinations.isEmpty)
        #expect(sample.destinations[0].shareURL == nil)
        #expect(!sample.destinations[0].isOnNetworkShare)
        #expect(sample.destinations[0].path == sample.ziel.plainPath)
    }

    @Test("Copy To: one item per destination, then Edit Destinations")
    func copyToMenu() throws {
        let action = TransferAction(function: .copyToFolder, settingsURL: sample.settingsFile)
        #expect(action.isAvailable(for: select(items.pdf, items.folder)))
        #expect(!action.isAvailable(for: FinderSelection(urls: [items.folder], isTargetedFolder: true)))
        #expect(!action.isAvailable(for: select(items.homePDF)))
        #expect(action.title(for: select(items.pdf)) == "Copy To")
        let variants = try #require(action.variants(for: select(items.pdf)))
        #expect(variants.map { $0.isSeparator ? "---" : "\($0.index) \($0.title)" } == [
            "0 Ziel (Transfer)", "1 Ziel (Andere)", "2 Weg", "3 Projekte", "---", "998 Edit Destinations…",
        ])
        #expect(variants.filter { !$0.isSeparator }.allSatisfy { $0.image != nil })
        #expect(variants.first?.image?.size == NSSize(width: 16, height: 16))
        let withoutDestinations = TransferAction(function: .copyToFolder, settingsURL: items.root.item("None.plist"))
        #expect(withoutDestinations.variants(for: select(items.pdf))?.filter { !$0.isSeparator }.map(\.title) == ["Edit Destinations…"])
    }

    @MainActor
    @Test("In the menu, Copy To is a submenu with the destinations of the real settings")
    func copyToSubmenu() {
        let menu = buildMenu(for: select(items.pdf), entries: [.function(.copyToFolder)])
        #expect(describe(menu) == [ExpectedMenu.copyTo])
        let parent = menu?.items.first
        #expect(parent?.submenu != nil)
        #expect(parent?.action != runAction)
        #expect(parent?.tag == 0)
    }

    @Test("Move To: only for own items whose folder may change")
    func moveToMenu() {
        let moveTo = TransferAction(function: .moveToFolder, settingsURL: sample.settingsFile)
        let copyTo = TransferAction(function: .copyToFolder, settingsURL: sample.settingsFile)
        #expect(moveTo.isAvailable(for: select(items.pdf, items.folder)))
        #expect(!moveTo.isAvailable(for: select(URL(filePath: "/System/Library/CoreServices/Finder.app"))))
        #expect(!moveTo.isAvailable(for: select(URL(filePath: "/etc/hosts"))))
        #expect(!moveTo.isAvailable(for: FinderSelection(urls: [items.folder], isTargetedFolder: true)))
        #expect(moveTo.title(for: select(items.pdf)) == "Move To")
        #expect(moveTo.variants(for: select(items.pdf))?.map(\.title) == copyTo.variants(for: select(items.pdf))?.map(\.title))
    }

    // MARK: Finding the destination

    @Test("Local folders: found or reported missing")
    func localFolders() throws {
        #expect(try Destinations.resolve(sample.destinations[0]).plainPath == sample.ziel.plainPath)
        #expect(throws: TransferError.destinationMissing("Weg")) {
            try Destinations.resolve(sample.destinations[2])
        }
    }

    @Test("Network shares: mounted under another name, or connected first")
    func networkShares() throws {
        let share = try items.root.makeFolder("Transfer/FakeVolume")
        try items.root.makeFolder("Transfer/FakeVolume/Projekte")
        var connected: [String] = []
        let mounted = try Destinations.resolve(sample.destinations[3], mountedVolumes: {
            [(URL(filePath: "/"), nil), (share, URL(string: "smb://dirk@NAS.local/gibtsnicht/"))]
        }, connect: { url in
            connected.append(url.absoluteString)
            return URL(filePath: "/nowhere")
        })
        #expect(mounted.plainPath == share.appending(path: "Projekte").plainPath)
        #expect(connected.isEmpty)

        let afterConnecting = try Destinations.resolve(sample.destinations[3], mountedVolumes: { [] }, connect: { url in
            connected.append(url.absoluteString)
            return share
        })
        #expect(afterConnecting.plainPath == share.appending(path: "Projekte").plainPath)
        #expect(connected == ["smb://nas.local/GibtsNicht"])

        #expect(throws: TransferError.connectionFailed("nas.local", 64)) {
            try Destinations.resolve(sample.destinations[3], mountedVolumes: { [] }, connect: { _ in throw TransferError.connectionFailed("nas.local", 64) })
        }
        let missingInShare = DestinationFolder(path: "/Volumes/X/Weg", shareURL: "smb://nas.local/X", pathInShare: "Weg")
        #expect(throws: TransferError.destinationMissing("Weg")) {
            try Destinations.resolve(missingInShare, mountedVolumes: { [(share, URL(string: "smb://nas.local/X"))] }, connect: { _ in share })
        }
    }

    @Test("Shares are the same regardless of user, case and slash")
    func sameShare() throws {
        #expect(Destinations.isSameShare(try #require(URL(string: "smb://dirk@NAS.local/Austausch/")), try #require(URL(string: "smb://nas.local/austausch"))))
        #expect(!Destinations.isSameShare(try #require(URL(string: "afp://nas.local/Austausch")), try #require(URL(string: "smb://nas.local/Austausch"))))
        #expect(!Destinations.isSameShare(try #require(URL(string: "smb://nas.local/A")), try #require(URL(string: "smb://nas.local/B"))))
    }

    // MARK: Copying

    @Test("Copying keeps the names, and numbers them the second time")
    func copying() throws {
        let sources = try sample.makeSources()
        #expect(try FileTransfers.transfer(sources, into: sample.ziel, moving: false).map(\.lastPathComponent) == ["Bericht.pdf", "Ordner", "my.folder", "Test.app"])
        #expect(try FileTransfers.transfer(sources, into: sample.ziel, moving: false).map(\.lastPathComponent) == ["Bericht 2.pdf", "Ordner 2", "my.folder 2", "Test 2.app"])
        #expect(try String(contentsOf: sample.ziel.appending(path: "Ordner 2/Inhalt/datei.txt"), encoding: .utf8) == "inhalt")
        #expect(FileManager.default.fileExists(atPath: sources[0].path(percentEncoded: false)))
    }

    @Test("A folder can't be copied into itself; similar names are fine")
    func copyingIntoItself() throws {
        let sources = try sample.makeSources()
        let folder = sources[1]
        #expect(throws: TransferError.intoItself("Ordner")) {
            try FileTransfers.transfer([folder], into: folder, moving: false)
        }
        #expect(throws: TransferError.intoItself("Ordner")) {
            try FileTransfers.transfer([folder], into: folder.appending(path: "Inhalt"), moving: false)
        }
        #expect(try FileTransfers.transfer([sources[2]], into: folder, moving: false).map(\.lastPathComponent) == ["my.folder"])
    }

    @Test("Copying asks before each item and stops when told")
    func stopping() throws {
        let sources = try sample.makeSources()
        var asked: [Int] = []
        let copied = try FileTransfers.transfer(sources, into: sample.otherZiel, moving: false) { index in
            asked.append(index)
            return index < 2
        }
        #expect(copied.map(\.lastPathComponent) == ["Bericht.pdf", "Ordner"])
        #expect(asked == [0, 1, 2])
    }

    @Test("Copying reports its progress; when cancelled, it copies nothing")
    func progress() throws {
        let sources = try sample.makeSources()
        let one = OperationProgress()
        #expect(try FileTransfers.transfer([sources[0]], to: sample.destinations[0], moving: false, progress: one).map(\.lastPathComponent) == ["Bericht.pdf"])
        #expect(one.message == "Copying “Bericht.pdf” to “Ziel”…")
        let two = OperationProgress()
        _ = try FileTransfers.transfer(Array(sources.prefix(2)), to: sample.destinations[1], moving: false, progress: two)
        #expect(two.message == "Copying 2 of 2 to “Ziel”…")
        let cancelled = OperationProgress()
        cancelled.cancel()
        #expect(try FileTransfers.transfer(sources, to: sample.destinations[1], moving: false, progress: cancelled).isEmpty)
    }

    @Test("Error messages")
    func errorMessages() {
        let errors: [TransferError] = [.intoItself("Ordner"), .movedIntoItself("Ordner"), .destinationMissing("Weg"), .connectionFailed("nas.local", 64)]
        #expect(errors.map(\.localizedDescription) == [
            "“Ordner” can’t be copied into itself.",
            "“Ordner” can’t be moved into itself.",
            "The folder “Weg” doesn’t exist. Choose it again in FinderMenu.",
            "FinderMenu couldn’t connect to “nas.local” (error 64).",
        ])
    }

    @MainActor
    @Test("Work in the background returns its result and passes errors on")
    func backgroundWork() throws {
        #expect(try BackgroundWork.run(title: "Test") { _ in 42 } == 42)
        #expect(throws: TransferError.intoItself("x")) {
            try BackgroundWork.run(title: "Test") { _ -> Int in throw TransferError.intoItself("x") }
        }
    }

    // MARK: Moving

    @Test("Moving takes the items away, numbers taken names and leaves existing files alone")
    func moving() throws {
        let target = try items.root.makeFolder("Move/Ziel")
        for name in ["a.txt", "b.txt"] {
            try items.root.makeFile("Move/\(name)", contents: name)
        }
        try items.root.makeFile("Move/Ziel/b.txt", contents: "alt")
        let moved = try FileTransfers.transfer(["a.txt", "b.txt"].map { items.root.item("Move/\($0)") }, into: target, moving: true)
        #expect(moved.map(\.lastPathComponent) == ["a.txt", "b 2.txt"])
        #expect(!FileManager.default.fileExists(atPath: items.root.item("Move/a.txt").path(percentEncoded: false)))
        #expect(!FileManager.default.fileExists(atPath: items.root.item("Move/b.txt").path(percentEncoded: false)))
        #expect(try String(contentsOf: target.appending(path: "b.txt"), encoding: .utf8) == "alt")
        #expect(try String(contentsOf: target.appending(path: "b 2.txt"), encoding: .utf8) == "b.txt")

        // An item that is already in the folder stays where it is.
        #expect(try FileTransfers.transfer([target.appending(path: "a.txt")], into: target, moving: true).map(\.lastPathComponent) == ["a.txt"])
        #expect(!FileManager.default.fileExists(atPath: target.appending(path: "a 2.txt").path(percentEncoded: false)))
    }

    @Test("Moving folders: not into themselves, otherwise with contents")
    func movingFolders() throws {
        let target = try items.root.makeFolder("Move/Ziel")
        let folder = try items.root.makeFolder("Move/Ordner")
        try items.root.makeFolder("Move/Ordner/Inhalt")
        #expect(throws: TransferError.movedIntoItself("Ordner")) {
            try FileTransfers.transfer([folder], into: folder.appending(path: "Inhalt"), moving: true)
        }
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "Inhalt").path(percentEncoded: false)))
        #expect(try FileTransfers.transfer([folder], into: target, moving: true).map(\.lastPathComponent) == ["Ordner"])
        #expect(FileManager.default.fileExists(atPath: target.appending(path: "Ordner/Inhalt").path(percentEncoded: false)))
    }

    @Test("Moving reports its progress")
    func movingProgress() throws {
        let target = try items.root.makeFolder("Move/Ziel")
        let file = try items.root.makeFile("Move/c.txt")
        let progress = OperationProgress()
        _ = try FileTransfers.transfer([file], to: DestinationFolder(folder: target), moving: true, progress: progress)
        #expect(progress.message == "Moving “c.txt” to “Ziel”…")
    }
}
