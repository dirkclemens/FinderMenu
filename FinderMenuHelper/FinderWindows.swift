import AppKit

/// How “New Window” places the current Finder window and the new one.
enum WindowArrangement {
    /// The current window on the left, the new one to its right.
    case sideBySide
    /// The current window on top, the new one below it.
    case stacked
}

/// Opens a folder in a new Finder window next to or below the current one, for “New Window”.
///
/// Only Finder can place its windows, so the helper asks it with AppleScript. The first time,
/// macOS asks the user whether FinderMenu may control Finder. macOS counts the helper's Apple
/// Events as FinderMenu.app's, so the question uses the app's `NSAppleEventsUsageDescription`;
/// without it, macOS declines without asking. The helper has the same text, just in case.
enum FinderWindows {
    /// Opens `folder` in a new Finder window of the same size as the front Finder window and
    /// places it to the right of that window or below it (see
    /// ``WindowLayout/pair(for:in:arrangement:)``). Without a Finder window there is no size to
    /// take, so Finder opens the folder as usual.
    @MainActor static func open(_ folder: URL, arrangement: WindowArrangement) throws {
        let screens = NSScreen.screens.map { (frame: $0.frame, visibleFrame: $0.visibleFrame) }
        guard let mainScreenHeight = screens.first?.frame.height else {
            NSWorkspace.shared.open(folder)
            return
        }
        do {
            let frontBounds = try run(frontWindowBoundsScript).flatMap(boundsList(from:))
            guard let frontWindow = frontBounds.flatMap({ WindowLayout.rect(fromFinderBounds: $0, mainScreenHeight: mainScreenHeight) }),
                  let area = WindowLayout.visibleFrame(for: frontWindow, screens: screens)
            else {
                NSWorkspace.shared.open(folder)
                return
            }
            let pair = WindowLayout.pair(for: frontWindow, in: area, arrangement: arrangement)
            _ = try run(arrangeScript(
                folder: folder.plainPath,
                currentBounds: WindowLayout.finderBounds(of: pair.current, mainScreenHeight: mainScreenHeight),
                newBounds: WindowLayout.finderBounds(of: pair.new, mainScreenHeight: mainScreenHeight)))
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

    /// Sets the front Finder window to `currentBounds`, if it's still there, and opens `folder` in
    /// a new window with `newBounds`. Bounds are `[left, top, right, bottom]` in Finder's
    /// coordinates.
    static func arrangeScript(folder: String, currentBounds: [Int], newBounds: [Int]) -> String {
        var lines = [#"tell application "Finder""#]
        lines.append("    if (count of Finder windows) > 0 then set bounds of front Finder window to \(list(currentBounds))")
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
    /// Where `window` and a new window of the same size go: the new one directly to the right of
    /// it, or directly below it. Both use Cocoa coordinates, in which y grows upwards.
    ///
    /// The pair starts where `window` is and only moves as far as needed to fit into `area`, the
    /// usable part of the screen; the current window may therefore move a bit. If two windows of
    /// that size don't fit next to each other, or one above the other, both get half of `area`
    /// in that direction and keep their size in the other one.
    static func pair(for window: CGRect, in area: CGRect, arrangement: WindowArrangement) -> (current: CGRect, new: CGRect) {
        var size = CGSize(width: min(window.width, area.width), height: min(window.height, area.height))
        switch arrangement {
        case .sideBySide:
            size.width = min(size.width, (area.width / 2).rounded(.down))
            let current = CGRect(
                x: clamp(window.minX, to: area.minX...(area.maxX - 2 * size.width)),
                y: clamp(window.minY, to: area.minY...(area.maxY - size.height)),
                width: size.width, height: size.height)
            return (current, current.offsetBy(dx: size.width, dy: 0))
        case .stacked:
            size.height = min(size.height, (area.height / 2).rounded(.down))
            // The current window keeps its top edge if there is room below it.
            let top = clamp(window.maxY, to: (area.minY + 2 * size.height)...area.maxY)
            let current = CGRect(
                x: clamp(window.minX, to: area.minX...(area.maxX - size.width)),
                y: top - size.height,
                width: size.width, height: size.height)
            return (current, current.offsetBy(dx: 0, dy: -size.height))
        }
    }

    private static func clamp(_ value: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
        min(max(value, range.lowerBound), range.upperBound)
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
