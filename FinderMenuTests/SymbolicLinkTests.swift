import Foundation
import Testing

@Suite("Make Symbolic Link")
struct SymbolicLinkTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("Offered for selected items that exist on a writable volume")
    func availability() {
        let action = MakeSymbolicLinkAction()
        #expect(action.isAvailable(for: select(items.pdf, items.folder, items.package, items.symlink)))
        #expect(action.title(for: select(items.pdf)) == "Make Symbolic Link")
        #expect(action.title(for: select(items.pdf, items.folder)) == "Make 2 Symbolic Links")
        #expect(!action.isAvailable(for: FinderSelection(urls: [items.folder], isTargetedFolder: true)))
        #expect(!action.isAvailable(for: select(items.homePDF)))
        #expect(!action.isAvailable(for: select(items.pdf, items.root.item("gibtsnicht.txt"))))
        #expect(!action.isAvailable(for: select(URL(filePath: "/"))))
        #expect(!action.isAvailable(for: select(URL(filePath: "/System/Library/CoreServices/Finder.app"))))
        #expect(!action.activatesHelper)
    }

    @Test("Free names are numbered like in Finder; a broken link counts as taken")
    func freeNames() throws {
        let names = try items.root.makeFolder("Names")
        #expect(FileNames.freeURL(in: names, name: "Untitled", pathExtension: "txt").lastPathComponent == "Untitled.txt")
        try items.root.makeFile("Names/Untitled.txt")
        try items.root.makeFile("Names/Untitled 2.txt")
        #expect(FileNames.freeURL(in: names, name: "Untitled", pathExtension: "txt").lastPathComponent == "Untitled 3.txt")
        try items.root.makeLink("Names/Broken", to: "nowhere")
        #expect(FileNames.freeURL(in: names, name: "Broken").lastPathComponent == "Broken 2")
    }

    @Test("The helper makes relative links next to the items")
    func links() throws {
        try items.root.makeFolder("Links/Ordner mit Leerzeichen")
        try items.root.makeFile("Links/Bericht.pdf", contents: "x")
        let links = try HelperOperations.run(HelperRequest(function: .makeSymbolicLink, paths: [
            items.root.item("Links/Bericht.pdf").plainPath,
            items.root.item("Links/Ordner mit Leerzeichen").plainPath,
        ]))
        #expect(links.map(\.lastPathComponent) == ["Bericht.pdf symlink", "Ordner mit Leerzeichen symlink"])
        #expect(try links.map { try FileManager.default.destinationOfSymbolicLink(atPath: $0.path(percentEncoded: false)) } == ["Bericht.pdf", "Ordner mit Leerzeichen"])
        #expect(links.map { $0.resolvingSymlinksInPath().lastPathComponent } == ["Bericht.pdf", "Ordner mit Leerzeichen"])
        #expect(FinderItem(url: links[1]).isFolder)
        #expect(try SymbolicLinks.make(for: [items.root.item("Links/Bericht.pdf")]).map(\.lastPathComponent) == ["Bericht.pdf symlink 2"])

        // Relative links keep working when the folder moves.
        try FileManager.default.moveItem(at: items.root.item("Links"), to: items.root.item("Links moved"))
        #expect(try String(contentsOf: items.root.item("Links moved/Bericht.pdf symlink"), encoding: .utf8) == "x")
    }

    @Test("A missing folder fails")
    func missingFolder() {
        #expect(throws: (any Error).self) {
            try SymbolicLinks.make(for: [items.root.item("Nirgends/x.txt")])
        }
    }
}
