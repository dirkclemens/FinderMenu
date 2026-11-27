import Foundation
import Testing

@Suite("Copy functions")
struct CopyActionTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("Copy Path")
    func copyPath() {
        let action = CopyPathAction()
        #expect(action.title(for: select(items.pdf)) == "Copy Path")
        #expect(action.title(for: select(items.pdf, items.folder, items.noExtension)) == "Copy 3 Paths")
        #expect(action.text(for: select(items.pdf, items.folder)) == "\(items.rootPath)/Bericht.pdf\n\(items.rootPath)/Ordner mit Leerzeichen")
        #expect(action.image(for: select(items.folder)) == nil)
    }

    @Test("Copy Name: titles name files, folders or both")
    func copyName() {
        let action = CopyNameAction()
        #expect(action.title(for: select(items.pdf)) == "Copy File Name")
        #expect(action.title(for: select(items.package)) == "Copy File Name")
        #expect(action.title(for: select(items.folder)) == "Copy Folder Name")
        #expect(action.title(for: select(items.symlink)) == "Copy Folder Name")
        #expect(action.title(for: select(items.pdf, items.umlaut)) == "Copy 2 File Names")
        #expect(action.title(for: select(items.folder, items.root.url)) == "Copy 2 Folder Names")
        #expect(action.title(for: select(items.pdf, items.folder, items.package)) == "Copy 3 Names")
        #expect(action.text(for: select(items.pdf, items.folder)) == "Bericht.pdf\nOrdner mit Leerzeichen")
    }

    @Test("Copy Name Without Extension: only for files, if one has an extension")
    func copyNameWithoutExtension() {
        let action = CopyNameWithoutExtensionAction()
        #expect(action.isAvailable(for: select(items.pdf)))
        #expect(action.isAvailable(for: select(items.package)))
        #expect(!action.isAvailable(for: select(items.noExtension)))
        #expect(action.isAvailable(for: select(items.noExtension, items.pdf)))
        #expect(!action.isAvailable(for: select(items.folder)))
        #expect(!action.isAvailable(for: select(items.pdf, items.folder)))
        #expect(action.title(for: select(items.pdf)) == "Copy File Name Without Extension")
        #expect(action.title(for: select(items.pdf, items.noExtension)) == "Copy 2 File Names Without Extension")
        #expect(action.text(for: select(items.pdf, items.noExtension, items.package)) == "Bericht\nREADME\nTest")
    }

    @Test("Copy Path with ~: only if an item is in the home folder")
    func copyHomeRelativePath() {
        let action = CopyHomeRelativePathAction()
        #expect(action.isAvailable(for: select(items.homePDF)))
        #expect(action.isAvailable(for: select(URL(filePath: HomeDirectory.path + "/"))))
        #expect(!action.isAvailable(for: select(items.pdf)))
        #expect(action.isAvailable(for: select(items.pdf, items.homePDF)))
        #expect(action.title(for: select(items.homePDF)) == "Copy Path with ~")
        #expect(action.title(for: select(items.homePDF, items.pdf)) == "Copy 2 Paths with ~")
        #expect(action.text(for: select(items.homePDF, items.pdf)) == "\(items.homePDFWithTilde)\n\(items.rootPath)/Bericht.pdf")
    }

    @Test("Copy Path for Terminal quotes paths and separates them with spaces")
    func copyTerminalPath() {
        let action = CopyTerminalPathAction()
        #expect(action.title(for: select(items.pdf)) == "Copy Path for Terminal")
        #expect(action.title(for: select(items.pdf, items.folder)) == "Copy 2 Paths for Terminal")
        #expect(action.text(for: select(items.pdf, items.folder)) == "\(items.rootPath)/Bericht.pdf '\(items.rootPath)/Ordner mit Leerzeichen'")
    }

    @Test("Copy “cd” Command: only for one folder")
    func copyChangeDirectoryCommand() {
        let action = CopyChangeDirectoryCommandAction()
        #expect(action.isAvailable(for: select(items.folder)))
        #expect(action.isAvailable(for: select(items.symlink)))
        #expect(!action.isAvailable(for: select(items.pdf)))
        #expect(!action.isAvailable(for: select(items.package)))
        #expect(!action.isAvailable(for: select(items.folder, items.symlink)))
        #expect(action.title(for: select(items.folder)) == "Copy “cd” Command")
        #expect(action.text(for: select(items.folder)) == "cd '\(items.rootPath)/Ordner mit Leerzeichen'")
    }

    @Test("Copy Markdown Link: links, images for images")
    func copyMarkdownLink() {
        let action = CopyMarkdownLinkAction()
        let rootURL = URL(filePath: items.rootPath, directoryHint: .isDirectory).absoluteString
        #expect(action.title(for: select(items.pdf)) == "Copy Markdown Link")
        #expect(action.title(for: select(items.jpeg)) == "Copy Markdown Image")
        #expect(action.title(for: select(items.jpeg, items.png)) == "Copy 2 Markdown Images")
        #expect(action.title(for: select(items.jpeg, items.pdf)) == "Copy 2 Markdown Links")
        #expect(action.text(for: select(items.pdf)) == "[Bericht.pdf](\(rootURL)Bericht.pdf)")
        #expect(action.text(for: select(items.jpeg)) == "![Foto.JPG](\(rootURL)Foto.JPG)")
        #expect(action.text(for: select(items.folder)) == "[Ordner mit Leerzeichen](\(rootURL)Ordner%20mit%20Leerzeichen/)")
    }

    @Test("Copy Markdown Link escapes brackets and encodes the address")
    func markdownEscaping() throws {
        let link = CopyMarkdownLinkAction().text(for: select(items.tricky))
        #expect(link.hasPrefix(#"[Bericht (final) \[v2\].pdf]("#))
        let separator = try #require(link.range(of: "]("))
        let address = link[separator.upperBound...].dropLast()
        #expect(!address.contains { " ()[]".contains($0) })
        #expect(URL(string: String(address))?.path(percentEncoded: false) == items.tricky.path(percentEncoded: false))
    }
}
