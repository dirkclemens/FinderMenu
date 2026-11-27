import Foundation
import Testing

@Suite("Launch as Administrator")
struct AdministratorLaunchTests {
    let items: SampleItems
    /// `Admin's Tools/mein tool`, an executable script
    let tool: URL
    let textEdit = URL(filePath: "/System/Applications/TextEdit.app/")

    init() throws {
        items = try SampleItems()
        tool = try items.root.makeFile("Admin's Tools/mein tool", contents: "#!/bin/sh\necho hi\n", permissions: 0o755)
    }

    @Test("Offered for one app or executable file")
    func availability() {
        let action = LaunchAsAdministratorAction()
        #expect(action.isAvailable(for: select(textEdit)))
        #expect(action.isAvailable(for: select(tool)))
        #expect(!action.isAvailable(for: select(items.pdf)))
        #expect(!action.isAvailable(for: select(items.folder)))
        #expect(!action.isAvailable(for: select(tool, textEdit)))
        #expect(!action.isAvailable(for: FinderSelection(urls: [textEdit], isTargetedFolder: true)))
        #expect(action.title(for: select(tool)) == "Launch as Administrator")
        // The terminal app comes to the front, not the helper.
        #expect(!action.activatesHelper)
    }

    @Test("The script for an app runs its program with sudo and deletes itself")
    func scriptForApp() throws {
        #expect(try AdministratorLaunch.scriptText(for: textEdit) == """
            #!/bin/zsh
            rm -f -- "$0"
            cd -- /System/Applications || exit 1
            print -r -- 'sudo -- /System/Applications/TextEdit.app/Contents/MacOS/TextEdit'
            sudo -- /System/Applications/TextEdit.app/Contents/MacOS/TextEdit

            """)
    }

    @Test("The script quotes paths, and zsh can read both scripts (without running them)")
    func quotingAndSyntax() throws {
        let toolScript = try AdministratorLaunch.scriptText(for: tool)
        let quotedFolder = items.root.item("Admin's Tools").plainPath.replacingOccurrences(of: "'", with: #"'\''"#)
        #expect(toolScript.contains("sudo -- '" + quotedFolder + "/mein tool'"))
        let appScript = try AdministratorLaunch.scriptText(for: textEdit)
        for script in [toolScript, appScript] {
            #expect(try runProcess("/bin/zsh", ["-n", "-c", script]).status == 0)
        }
    }

    @Test("Apps without program and missing files fail")
    func failures() {
        #expect(throws: AdministratorLaunchError.self) {
            try AdministratorLaunch.scriptText(for: items.package)
        }
        #expect(AdministratorLaunchError.noProgram("Test.app").localizedDescription == "“Test.app” contains no program to launch.")
        #expect(throws: (any Error).self) {
            try AdministratorLaunch.scriptText(for: items.root.item("gibtsnicht"))
        }
    }

    @Test("The script opens in the chosen terminal app if it can run .command files")
    func terminal() {
        #expect(AdministratorLaunch.runsCommandFiles(URL(filePath: "/System/Applications/Utilities/Terminal.app")))
        #expect(!AdministratorLaunch.runsCommandFiles(URL(filePath: "/System/Applications/Calculator.app")))
        #expect(AdministratorLaunch.terminalURL(for: SharedSettings()).lastPathComponent == "Terminal.app")
        #expect(AdministratorLaunch.terminalURL(for: SharedSettings(terminalBundleIdentifier: "com.apple.calculator")).lastPathComponent == "Terminal.app")
    }

    @Test("iTerm is used when it's chosen", .enabled(if: TerminalApp(bundleIdentifier: "com.googlecode.iterm2") != nil))
    func iTerm() {
        #expect(AdministratorLaunch.terminalURL(for: SharedSettings(terminalBundleIdentifier: "com.googlecode.iterm2")).lastPathComponent == "iTerm.app")
    }
}
