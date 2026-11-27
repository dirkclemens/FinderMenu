import Foundation
import Testing
import UniformTypeIdentifiers

@Suite("FinderItem and FinderSelection")
struct FinderSelectionTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("A folder: path without slash at the end, name and type")
    func folder() {
        let folder = FinderItem(url: items.folder)
        #expect(folder.isFolder)
        #expect(folder.isDirectory)
        #expect(folder.path == items.rootPath + "/Ordner mit Leerzeichen")
        #expect(folder.name == "Ordner mit Leerzeichen")
        #expect(folder.conforms(to: .folder))
    }

    @Test("A package is a directory but counts as file")
    func package() {
        let package = FinderItem(url: items.package)
        #expect(!package.isFolder)
        #expect(package.isDirectory)
        #expect(package.path == items.rootPath + "/Test.app")
        #expect(package.conforms(to: .application))
        #expect(package.conforms(to: .applicationBundle))
    }

    @Test("A file: path, name and type")
    func file() {
        let pdf = FinderItem(url: items.pdf)
        #expect(!pdf.isFolder)
        #expect(pdf.path == items.rootPath + "/Bericht.pdf")
        #expect(pdf.conforms(to: .pdf))
        #expect(!pdf.conforms(to: .image))
        #expect(FinderItem(url: items.umlaut).name == "Ärger.txt")
        #expect(FinderItem(url: items.jpeg).conforms(to: .image))
    }

    @Test("The root folder keeps its slash")
    func rootFolder() {
        #expect(FinderItem(url: URL(filePath: "/")).path == "/")
    }

    @Test("Missing items: a slash marks a folder, the extension sets the type")
    func missingItems() {
        #expect(FinderItem(url: items.root.item("gibtsnicht/")).isFolder)
        #expect(FinderItem(url: items.root.item("x.png")).conforms(to: .png))
        #expect(!FinderItem(url: items.root.item("gibtsnicht.txt")).exists)
        #expect(FinderItem(url: items.pdf).exists)
    }

    @Test("A symbolic link to a folder is a folder and keeps its own path")
    func symbolicLink() {
        let link = FinderItem(url: items.symlink)
        #expect(link.isFolder)
        #expect(link.path == items.rootPath + "/Link zum Ordner")
        #expect(link.conforms(to: .folder))
    }

    @Test("Name without extension", arguments: [
        ("Bericht.pdf", "Bericht"), ("README", "README"), (".gitignore", ".gitignore"),
        ("archiv.tar.gz", "archiv.tar"), ("Datei.", "Datei."), ("Test.app/", "Test"),
    ])
    func nameWithoutExtension(name: String, expected: String) {
        #expect(FinderItem(url: items.root.item(name)).nameWithoutExtension == expected)
    }

    @Test("Volume, owner and permissions")
    func volumeOwnerAndPermissions() {
        #expect(FinderItem(url: URL(filePath: "/System/Library")).isOnReadOnlyVolume)
        #expect(!FinderItem(url: items.folder).isOnReadOnlyVolume)
        #expect(FinderItem(url: items.pdf).isOwnedByCurrentUser)
        #expect(!FinderItem(url: URL(filePath: "/System/Library/CoreServices/SystemVersion.plist")).isOwnedByCurrentUser)
        #expect(FinderItem(url: items.pdf).permissions == 0o644)
        #expect(FinderItem(url: items.folder).permissions == 0o755)
        #expect(FinderItem(url: items.homePDF).permissions == nil)
    }

    @Test("isWritable agrees with access(2), which is reliable outside the sandbox")
    func writable() {
        let paths = [items.rootPath, "/Applications", "/System/Library", "/etc", "/tmp", HomeDirectory.path + "/Library", "/Library", "/usr/local"]
        for path in paths where FileManager.default.fileExists(atPath: path) {
            #expect(FinderItem(url: URL(filePath: path)).isWritable == (access(path, W_OK) == 0), "\(path)")
        }
    }

    @Test("Selections: one item, folders, files and types")
    func selections() {
        #expect(select(items.pdf).singleItem?.name == "Bericht.pdf")
        #expect(select(items.pdf, items.folder).singleItem == nil)
        #expect(select(items.pdf, items.folder).containsFolders)
        #expect(select(items.folder, items.symlink).containsOnlyFolders)
        #expect(!select(items.pdf, items.folder).containsOnlyFolders)
        #expect(select(items.pdf, items.package).containsOnlyFiles)
        #expect(!select(items.pdf, items.folder).containsOnlyFiles)
        #expect(!select().containsOnlyFiles)
        #expect(!select().containsOnlyFolders)
        #expect(select(items.jpeg, items.png).allConform(to: .image))
        #expect(!select(items.jpeg, items.pdf).allConform(to: .image))
        #expect(!select(items.folder).isTargetedFolder)
        #expect(FinderSelection(urls: [items.folder], isTargetedFolder: true).isTargetedFolder)
    }
}
