import AppKit
import Testing

@Suite("Shared settings")
struct SettingsTests {
    let folder: TemporaryFolder

    init() throws {
        folder = try TemporaryFolder()
    }

    @Test("The settings file lies outside the sandbox containers")
    func fileLocation() {
        #expect(SharedSettings.fileURL.path(percentEncoded: false) == HomeDirectory.path + "/Library/Application Support/de.adcore.FinderMenu/Settings.plist")
    }

    @Test("Without a file, the defaults apply")
    func defaultsWithoutFile() {
        #expect(SharedSettings.load(from: folder.item("Settings.plist")) == SharedSettings())
    }

    @Test("Saving and loading keeps the settings, as XML property list")
    func roundTrip() throws {
        let file = folder.item("Settings.plist")
        try SharedSettings(terminalBundleIdentifier: "com.googlecode.iterm2").save(to: file)
        #expect(SharedSettings.load(from: file).terminalBundleIdentifier == "com.googlecode.iterm2")
        #expect(try String(contentsOf: file, encoding: .utf8).contains("<key>terminalBundleIdentifier</key>"))
    }

    @Test("A damaged file gives the defaults")
    func damagedFile() throws {
        let file = try folder.makeFile("Corrupt.plist", contents: "no plist")
        #expect(SharedSettings.load(from: file) == SharedSettings())
    }

    @Test("Updating keeps the other settings")
    func update() throws {
        let file = folder.item("Settings.plist")
        try SharedSettings(terminalBundleIdentifier: "com.googlecode.iterm2").save(to: file)
        try SharedSettings.update(at: file) { $0.setVisible(false, for: .copyMarkdownLink) }
        let updated = SharedSettings.load(from: file)
        #expect(updated.terminalBundleIdentifier == "com.googlecode.iterm2")
        #expect(updated.hiddenFunctions == ["copyMarkdownLink"])
    }

    @Test("Switched-off functions are stored sorted; unknown ones are ignored")
    func visibility() {
        var settings = SharedSettings()
        settings.setVisible(false, for: .openInTerminal)
        settings.setVisible(false, for: .copyName)
        #expect(settings.hiddenFunctions == ["copyName", "openInTerminal"])
        #expect(!settings.isVisible(.copyName))
        settings.setVisible(true, for: .copyName)
        settings.setVisible(true, for: .openInTerminal)
        #expect(settings.hiddenFunctions == nil)
        #expect(SharedSettings(hiddenFunctions: ["removedFunction"]).isVisible(.copyPath))
    }
}

@Suite("Terminal apps and Open in Terminal")
struct TerminalTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("Installed apps are found by bundle identifier")
    func resolving() {
        #expect(TerminalApp(bundleIdentifier: "com.example.does-not-exist") == nil)
        #expect(TerminalApp(bundleIdentifier: "com.apple.Terminal")?.name == "Terminal")
        #expect(TerminalApp.installed.map(\.bundleIdentifier).contains("com.apple.Terminal"))
        #expect(TerminalApp.installed.allSatisfy { TerminalApp.knownBundleIdentifiers.contains($0.bundleIdentifier) })
        #expect(TerminalApp(bundleIdentifier: "com.apple.Terminal")?.icon.size == NSSize(width: 16, height: 16))
    }

    @Test("The chosen app is used if it's installed, Terminal otherwise")
    func preferred() {
        #expect(TerminalApp.preferred(in: SharedSettings())?.name == "Terminal")
        #expect(TerminalApp.preferred(in: SharedSettings(terminalBundleIdentifier: "com.example.gone"))?.name == "Terminal")
        // Any installed app shows that the chosen one is used; TextEdit is on every Mac.
        #expect(TerminalApp.preferred(in: SharedSettings(terminalBundleIdentifier: "com.apple.TextEdit"))?.name == "TextEdit")
    }

    @Test("Open in Terminal: only for folders; the title names the chosen app")
    func openInTerminal() throws {
        let settingsFile = items.root.item("Settings.plist")
        try SharedSettings(terminalBundleIdentifier: "com.apple.TextEdit").save(to: settingsFile)
        let chosen = OpenInTerminalAction(settingsURL: settingsFile)
        let standard = OpenInTerminalAction(settingsURL: items.root.item("Missing.plist"))
        #expect(chosen.isAvailable(for: select(items.folder)))
        #expect(chosen.isAvailable(for: select(items.symlink)))
        #expect(chosen.isAvailable(for: select(items.folder, items.symlink)))
        #expect(!chosen.isAvailable(for: select(items.pdf)))
        #expect(!chosen.isAvailable(for: select(items.package)))
        #expect(!chosen.isAvailable(for: select(items.folder, items.pdf)))
        #expect(chosen.title(for: select(items.folder)) == "Open in TextEdit")
        #expect(chosen.title(for: select(items.folder, items.symlink)) == "Open 2 Folders in TextEdit")
        #expect(standard.title(for: select(items.folder)) == "Open in Terminal")
        #expect(chosen.image(for: select(items.folder))?.size == NSSize(width: 16, height: 16))
    }
}
