import Foundation

/// The files and folders that most tests work with, in a new ``TemporaryFolder``.
///
/// The URLs look like the ones Finder delivers: folders and packages end with a slash.
final class SampleItems {
    let root: TemporaryFolder
    /// `Ordner mit Leerzeichen/`
    let folder: URL
    /// `Test.app/`, a package that contains no program
    let package: URL
    /// `Bericht.pdf`
    let pdf: URL
    /// `Ärger.txt`
    let umlaut: URL
    /// `README`
    let noExtension: URL
    /// `Foto.JPG`
    let jpeg: URL
    /// `Grafik.png`
    let png: URL
    /// `Link zum Ordner`, a symbolic link to ``folder``
    let symlink: URL
    /// `Bericht (final) [v2].pdf`
    let tricky: URL
    /// `Bericht.pdf` in a folder of the home folder that doesn't exist
    let homePDF: URL
    /// ``homePDF`` written with `~`
    let homePDFWithTilde: String

    init() throws {
        root = try TemporaryFolder()
        folder = try root.makeFolder("Ordner mit Leerzeichen")
        package = try root.makeFolder("Test.app")
        try root.makeFolder("Test.app/Contents")
        pdf = try root.makeFile("Bericht.pdf")
        umlaut = try root.makeFile("Ärger.txt")
        noExtension = try root.makeFile("README")
        jpeg = try root.makeFile("Foto.JPG")
        png = try root.makeFile("Grafik.png")
        tricky = try root.makeFile("Bericht (final) [v2].pdf")
        for name in [".gitignore", "archiv.tar.gz", "Datei."] {
            try root.makeFile(name)
        }
        symlink = try root.makeLink("Link zum Ordner", to: folder.plainPath)

        let missingFolder = "FinderMenuTests-\(UUID().uuidString)"
        homePDF = URL(filePath: HomeDirectory.path).appending(path: "\(missingFolder)/Bericht.pdf")
        homePDFWithTilde = "~/\(missingFolder)/Bericht.pdf"
    }

    /// The path of the folder that contains the items, without a slash at the end.
    var rootPath: String {
        root.path
    }
}

/// The selection of `urls`, as after selecting them in Finder.
func select(_ urls: URL...) -> FinderSelection {
    FinderSelection(urls: urls)
}
