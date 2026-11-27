import Foundation
import Testing

@Suite("New File: availability")
struct NewFileAvailabilityTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("Offered for one writable folder, also for the window background")
    func availability() {
        let action = NewFileAction(function: .newTextFile)
        #expect(action.isAvailable(for: select(items.folder)))
        #expect(action.isAvailable(for: FinderSelection(urls: [items.folder], isTargetedFolder: true)))
        #expect(!action.isAvailable(for: select(items.pdf)))
        #expect(!action.isAvailable(for: select(items.package)))
        #expect(!action.isAvailable(for: select(items.folder, items.symlink)))
        #expect(!action.isAvailable(for: select(URL(filePath: "/System/Library/"))))
        #expect(!action.isAvailable(for: select(items.root.item("gibtsnicht/"))))
    }

    @Test("Titles, and the helper comes to the front for the dialog")
    func titles() {
        let functions: [MenuFunction] = [.newTextFile, .newMarkdownFile, .newShellScript, .newEmptyFile]
        #expect(functions.map { NewFileAction(function: $0).title(for: select(items.folder)) } == ["Text File…", "Markdown File…", "Shell Script…", "Empty File…"])
        #expect(NewFileAction(function: .newTextFile).activatesHelper)
    }
}

extension FilePermissionTests {
    @Suite("New File: creating files")
    struct NewFileTests {
        let folder: TemporaryFolder

        init() throws {
            folder = try TemporaryFolder()
        }

        /// Runs a New File function in the test folder. `name` stands for what the user types in
        /// the dialog; `nil` takes the suggestion.
        private func newFile(_ function: MenuFunction, name: String? = nil) throws -> [String] {
            try HelperOperations.run(HelperRequest(function: function, paths: [folder.path])) { _, _, suggestion in
                name ?? suggestion
            }.map(\.lastPathComponent)
        }

        @Test("Suggested names are numbered like in TextEdit")
        func suggestedNames() throws {
            #expect(try newFile(.newTextFile) == ["Untitled.txt"])
            #expect(try newFile(.newTextFile) == ["Untitled 2.txt"])
            #expect(try newFile(.newMarkdownFile) == ["Untitled.md"])
            #expect(try newFile(.newEmptyFile) == ["Untitled"])
            #expect(try Data(contentsOf: folder.item("Untitled.txt")).isEmpty)
            let template = try #require(NewFiles.template(for: .newTextFile))
            #expect(NewFiles.suggestedName(for: template, in: folder.url) == "Untitled 3.txt")
        }

        @Test("A new shell script is executable and runs")
        func shellScript() throws {
            #expect(try newFile(.newShellScript) == ["Untitled.sh"])
            let script = folder.item("Untitled.sh")
            #expect(try String(contentsOf: script, encoding: .utf8) == "#!/bin/zsh\n\n")
            // New files get 0o666 without the umask, then the execute bits.
            let umask = currentUmask()
            #expect(FinderItem(url: script).permissions == Permissions.makingExecutable(0o666 & ~umask, umask: umask))
            #expect(try runProcess(script.path(percentEncoded: false)).status == 0)
        }

        @Test("The name from the dialog, without spaces around it; Cancel creates nothing")
        func nameFromDialog() throws {
            #expect(try newFile(.newMarkdownFile, name: "  Notizen.md ") == ["Notizen.md"])
            let cancelled = try HelperOperations.run(HelperRequest(function: .newTextFile, paths: [folder.path])) { _, _, _ in nil }
            #expect(cancelled.isEmpty)
        }

        @Test("A taken name fails and leaves the file alone")
        func takenName() throws {
            try folder.makeFile("Vorhanden.txt", contents: "behalten")
            #expect(throws: (any Error).self) {
                try newFile(.newTextFile, name: "Vorhanden.txt")
            }
            #expect(try String(contentsOf: folder.item("Vorhanden.txt"), encoding: .utf8) == "behalten")
        }

        @Test("Names that can't be file names fail", arguments: ["", "   ", ".", "..", "a/b"])
        func invalidName(name: String) {
            #expect(throws: NewFileError.self) {
                try newFile(.newTextFile, name: name)
            }
        }

        @Test("Error message")
        func errorMessage() {
            #expect(NewFileError.invalidName("a/b").localizedDescription == "“a/b” can’t be used as a file name.")
        }
    }
}
