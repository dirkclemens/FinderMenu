import AppKit

/// How “New Window” places the current Finder window and the new one.
enum WindowArrangement {
    /// The current window on the left half of the screen, the new one on the right.
    case sideBySide
    /// The current window on the top half of the screen, the new one below.
    case stacked
}

/// Opens a folder in a new Finder window next to or below the current one, for “New Window”.
///
/// Only Finder can place its windows, so the helper asks it with AppleScript. The first time,
/// macOS asks the user whether FinderMenu may control Finder. macOS counts the helper's Apple
/// Events as FinderMenu.app's, so the question uses the app's `NSAppleEventsUsageDescription`;
/// without it, macOS declines without asking. The helper has the same text, just in case.
enum FinderWindows {
    /// Splits the usable area of the screen that shows the front Finder window and gives the
    /// halves to that window and to a new window that shows `folder`. Without a Finder window,
    /// only the new window opens, in its half.
    @MainActor static func open(_ folder: URL, arrangement: WindowArrangement) throws {
        let screens = NSScreen.screens.map { (frame: $0.frame, visibleFrame: $0.visibleFrame) }
        guard let mainScreenHeight = screens.first?.frame.height else {
            NSWorkspace.shared.open(folder)
            return
        }
        do {
            let frontBounds = try run(frontWindowBoundsScript).flatMap(boundsList(from:))
            let frontWindow = frontBounds.flatMap { WindowLayout.rect(fromFinderBounds: $0, mainScreenHeight: mainScreenHeight) }
            guard let area = WindowLayout.visibleFrame(for: frontWindow, screens: screens) else {
                NSWorkspace.shared.open(folder)
                return
            }
            let halves = WindowLayout.halves(of: area, arrangement: arrangement)
            _ = try run(arrangeScript(
                folder: folder.plainPath,
                currentBounds: frontWindow == nil ? nil : WindowLayout.finderBounds(of: halves.current, mainScreenHeight: mainScreenHeight),
                newBounds: WindowLayout.finderBounds(of: halves.new, mainScreenHeight: mainScreenHeight)))
        } catch FinderWindowError.notAllowed {
            // Show the folder at least, then explain how to allow the rest.
            NSWorkspace.shared.open(folder)
            throw FinderWindowError.notAllowed
        }
    }

    /// Returns the bounds of the front Finder window as `{left, top, right, bottom}`, or nothing
    /// if there is no Finder window.
    static let frontWindowBoundsScript = """
        tell application "Finder"
            if (count of Finder windows) > 0 then return bounds of front Finder window
        end tell
        """

    /// Sets the front Finder window to `currentBounds`, unless it's `nil`, and opens `folder` in
    /// a new window with `newBounds`. Bounds are `[left, top, right, bottom]` in Finder's
    /// coordinates.
    static func arrangeScript(folder: String, currentBounds: [Int]?, newBounds: [Int]) -> String {
        var lines = [#"tell application "Finder""#]
        if let currentBounds {
            lines.append("    if (count of Finder windows) > 0 then set bounds of front Finder window to \(list(currentBounds))")
        }
        lines.append("    set newWindow to make new Finder window to (POSIX file \(appleScriptString(folder)) as alias)")
        lines.append("    set bounds of newWindow to \(list(newBounds))")
        lines.append("    activate")
        lines.append("end tell")
        return lines.joined(separator: "\n") + "\n"
    }

    /// `text` as AppleScript string literal, with backslashes and quotes escaped.
    static func appleScriptString(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    private static func list(_ numbers: [Int]) -> String {
        "{" + numbers.map(String.init).joined(separator: ", ") + "}"
    }

    /// The four numbers of a bounds list that AppleScript returned.
    private static func boundsList(from descriptor: NSAppleEventDescriptor) -> [Int]? {
        guard descriptor.numberOfItems == 4 else { return nil }
        return (1...4).compactMap { descriptor.atIndex($0).map { Int($0.int32Value) } }
    }

    /// Runs `source` and returns its result.
    @MainActor private static func run(_ source: String) throws -> NSAppleEventDescriptor? {
        guard let script = NSAppleScript(source: source) else { throw FinderWindowError.script("") }
        var errorInfo: NSDictionary?
        let result = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            // errAEEventNotPermitted: the user didn't allow FinderMenu to control Finder.
            if errorInfo[NSAppleScript.errorNumber] as? Int == -1743 {
                throw FinderWindowError.notAllowed
            }
            throw FinderWindowError.script(errorInfo[NSAppleScript.errorMessage] as? String ?? "")
        }
        return result
    }
}

/// Screen geometry for ``FinderWindows``.
enum WindowLayout {
    /// The two halves of `area`: left and right, or top and bottom. The first one is for the
    /// current window. Both use Cocoa coordinates, in which y grows upwards.
    static func halves(of area: CGRect, arrangement: WindowArrangement) -> (current: CGRect, new: CGRect) {
        switch arrangement {
        case .sideBySide:
            let width = (area.width / 2).rounded(.down)
            return (CGRect(x: area.minX, y: area.minY, width: width, height: area.height),
                    CGRect(x: area.minX + width, y: area.minY, width: area.width - width, height: area.height))
        case .stacked:
            let height = (area.height / 2).rounded(.down)
            return (CGRect(x: area.minX, y: area.maxY - height, width: area.width, height: height),
                    CGRect(x: area.minX, y: area.minY, width: area.width, height: area.height - height))
        }
    }

    /// `rect` in Cocoa coordinates (origin at the bottom left of the main screen, y up) as
    /// Finder's bounds `[left, top, right, bottom]` (origin at the top left, y down).
    static func finderBounds(of rect: CGRect, mainScreenHeight: CGFloat) -> [Int] {
        [Int(rect.minX), Int(mainScreenHeight - rect.maxY), Int(rect.maxX), Int(mainScreenHeight - rect.minY)]
    }

    /// The opposite of ``finderBounds(of:mainScreenHeight:)``; `nil` unless there are four numbers.
    static func rect(fromFinderBounds bounds: [Int], mainScreenHeight: CGFloat) -> CGRect? {
        guard bounds.count == 4 else { return nil }
        return CGRect(x: CGFloat(bounds[0]), y: mainScreenHeight - CGFloat(bounds[3]),
                      width: CGFloat(bounds[2] - bounds[0]), height: CGFloat(bounds[3] - bounds[1]))
    }

    /// The usable area, without menu bar and Dock, of the screen that shows most of `window`;
    /// the first screen's if there is no window.
    static func visibleFrame(for window: CGRect?, screens: [(frame: CGRect, visibleFrame: CGRect)]) -> CGRect? {
        guard let window else { return screens.first?.visibleFrame }
        func overlap(_ frame: CGRect) -> CGFloat {
            let common = frame.intersection(window)
            return common.isNull ? 0 : common.width * common.height
        }
        return screens.max { overlap($0.frame) < overlap($1.frame) }?.visibleFrame
    }
}

enum FinderWindowError: LocalizedError, Equatable {
    /// The user didn't allow FinderMenu to control Finder.
    case notAllowed
    /// AppleScript reported another error.
    case script(String)

    var errorDescription: String? {
        switch self {
        case .notAllowed:
            String(localized: "FinderMenu isn’t allowed to control Finder. Allow it in System Settings under Privacy & Security > Automation.", comment: "Error message of New Window")
        case .script(let message):
            message
        }
    }
}
