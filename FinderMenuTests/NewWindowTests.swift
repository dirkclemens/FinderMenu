import CoreGraphics
import Foundation
import Testing

/// A 1512×982 main screen with the menu bar (24) and the Dock (70) at the bottom, and a second
/// 1920×1080 screen to its right without Dock.
private let mainScreen = (frame: CGRect(x: 0, y: 0, width: 1512, height: 982), visibleFrame: CGRect(x: 0, y: 70, width: 1512, height: 888))
private let rightScreen = (frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080), visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1080))

/// Whether `osacompile` can check AppleScript against Finder's dictionary.
private let canCompileAppleScript = FileManager.default.isExecutableFile(atPath: "/usr/bin/osacompile")

@Suite("New Window")
struct NewWindowTests {
    let items: SampleItems

    init() throws {
        items = try SampleItems()
    }

    @Test("Offered for one folder, also for the window background")
    func availability() {
        let sideBySide = NewWindowAction(function: .openWindowSideBySide)
        let stacked = NewWindowAction(function: .openWindowStacked)
        #expect(sideBySide.isAvailable(for: select(items.folder)))
        #expect(sideBySide.isAvailable(for: FinderSelection(urls: [items.folder], isTargetedFolder: true)))
        #expect(!sideBySide.isAvailable(for: select(items.pdf)))
        #expect(!sideBySide.isAvailable(for: select(items.package)))
        #expect(!stacked.isAvailable(for: select(items.folder, items.symlink)))
        #expect(sideBySide.title(for: select(items.folder)) == "Side by Side")
        #expect(stacked.title(for: select(items.folder)) == "One Above the Other")
    }

    @Test("The new window has the size of the current one and sits right next to it or below it")
    func sameSize() {
        let window = CGRect(x: 100, y: 400, width: 600, height: 300)
        let sideBySide = WindowLayout.pair(for: window, in: mainScreen.visibleFrame, arrangement: .sideBySide)
        #expect(sideBySide.current == window)
        #expect(sideBySide.new == CGRect(x: 700, y: 400, width: 600, height: 300))
        let stacked = WindowLayout.pair(for: window, in: mainScreen.visibleFrame, arrangement: .stacked)
        #expect(stacked.current == window)
        #expect(stacked.new == CGRect(x: 100, y: 100, width: 600, height: 300))
    }

    @Test("Near the edge of the screen both windows move just far enough to fit")
    func edges() {
        // Too far right for a second window: the pair moves left.
        let right = WindowLayout.pair(for: CGRect(x: 1000, y: 300, width: 600, height: 400), in: mainScreen.visibleFrame, arrangement: .sideBySide)
        #expect(right.current == CGRect(x: 312, y: 300, width: 600, height: 400))
        #expect(right.new == CGRect(x: 912, y: 300, width: 600, height: 400))
        // Too close to the Dock for a window below: the pair moves up.
        let low = WindowLayout.pair(for: CGRect(x: 100, y: 100, width: 600, height: 300), in: mainScreen.visibleFrame, arrangement: .stacked)
        #expect(low.current == CGRect(x: 100, y: 370, width: 600, height: 300))
        #expect(low.new == CGRect(x: 100, y: 70, width: 600, height: 300))
        // Partly off the screen: the pair moves onto it.
        let outside = WindowLayout.pair(for: CGRect(x: -50, y: 900, width: 700, height: 200), in: mainScreen.visibleFrame, arrangement: .sideBySide)
        #expect(outside.current == CGRect(x: 0, y: 758, width: 700, height: 200))
        #expect(outside.new == CGRect(x: 700, y: 758, width: 700, height: 200))
    }

    @Test("Windows too large for two get half of the screen in that direction only")
    func tooLarge() {
        let wide = WindowLayout.pair(for: CGRect(x: 100, y: 300, width: 900, height: 400), in: mainScreen.visibleFrame, arrangement: .sideBySide)
        #expect(wide.current == CGRect(x: 0, y: 300, width: 756, height: 400))
        #expect(wide.new == CGRect(x: 756, y: 300, width: 756, height: 400))
        let tall = WindowLayout.pair(for: CGRect(x: 100, y: 200, width: 600, height: 700), in: mainScreen.visibleFrame, arrangement: .stacked)
        #expect(tall.current == CGRect(x: 100, y: 514, width: 600, height: 444))
        #expect(tall.new == CGRect(x: 100, y: 70, width: 600, height: 444))
        // On the second screen, its area counts.
        let second = WindowLayout.pair(for: CGRect(x: 1600, y: 100, width: 1200, height: 500), in: rightScreen.visibleFrame, arrangement: .sideBySide)
        #expect(second.current == CGRect(x: 1512, y: 100, width: 960, height: 500))
        #expect(second.new == CGRect(x: 2472, y: 100, width: 960, height: 500))
    }

    @Test("Finder's bounds count from the top left of the main screen")
    func finderBounds() {
        #expect(WindowLayout.finderBounds(of: CGRect(x: 0, y: 70, width: 756, height: 888), mainScreenHeight: 982) == [0, 24, 756, 912])
        #expect(WindowLayout.finderBounds(of: CGRect(x: 0, y: 70, width: 1512, height: 444), mainScreenHeight: 982) == [0, 468, 1512, 912])
        let rect = WindowLayout.rect(fromFinderBounds: [100, 50, 900, 650], mainScreenHeight: 982)
        #expect(rect.map { WindowLayout.finderBounds(of: $0, mainScreenHeight: 982) } == [100, 50, 900, 650])
        #expect(WindowLayout.rect(fromFinderBounds: [1, 2, 3], mainScreenHeight: 982) == nil)
    }

    @Test("The windows use the screen that shows most of the front window")
    func screens() {
        let screens = [mainScreen, rightScreen]
        #expect(WindowLayout.visibleFrame(for: CGRect(x: 1800, y: 200, width: 800, height: 600), screens: screens) == rightScreen.visibleFrame)
        #expect(WindowLayout.visibleFrame(for: CGRect(x: 1000, y: 200, width: 600, height: 600), screens: screens) == mainScreen.visibleFrame)
        #expect(WindowLayout.visibleFrame(for: nil, screens: screens) == mainScreen.visibleFrame)
        #expect(WindowLayout.visibleFrame(for: CGRect(x: -5000, y: 0, width: 10, height: 10), screens: screens) != nil)
    }

    @Test("AppleScript strings and the script that arranges the windows")
    func scripts() {
        #expect(FinderWindows.appleScriptString(#"/a "b" \c"#) == #""/a \"b\" \\c""#)
        let script = FinderWindows.arrangeScript(folder: #"/Users/name/Projekte/"Neu" \ Test"#, currentBounds: [0, 24, 756, 912], newBounds: [756, 24, 1512, 912])
        #expect(script == """
            tell application "Finder"
                if (count of Finder windows) > 0 then set bounds of front Finder window to {0, 24, 756, 912}
                set newWindow to make new Finder window to (POSIX file "/Users/name/Projekte/\\"Neu\\" \\\\ Test" as alias)
                set bounds of newWindow to {756, 24, 1512, 912}
                activate
            end tell

            """)
        #expect(FinderWindowError.notAllowed.localizedDescription == "FinderMenu isn’t allowed to control Finder. Allow it in System Settings under Privacy & Security > Automation.")
    }

    @Test("The scripts compile against Finder's dictionary (without running them)", .enabled(if: canCompileAppleScript))
    func compiling() throws {
        let scripts = [
            "bounds": FinderWindows.frontWindowBoundsScript,
            "arrange": FinderWindows.arrangeScript(folder: #"/Users/name/"Neu" \ Test"#, currentBounds: [0, 24, 756, 912], newBounds: [756, 24, 1512, 912]),
        ]
        for (name, text) in scripts {
            let source = try items.root.makeFile("\(name).applescript", contents: text)
            let compiled = items.root.item("\(name).scpt").path(percentEncoded: false)
            #expect(try runProcess("/usr/bin/osacompile", ["-o", compiled, source.path(percentEncoded: false)]).status == 0, "\(name)")
        }
    }
}
