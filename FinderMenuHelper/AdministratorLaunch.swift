import AppKit

/// Runs an app or executable file with `sudo` in a terminal app, for “Launch as Administrator”.
///
/// The helper writes a small script (`.command`) that changes to the item's folder, shows the
/// command and runs it with `sudo`, and opens it in the terminal app. The terminal asks for the
/// password. The script deletes itself when it starts. Because the helper runs outside the
/// sandbox, the script isn't quarantined, so the terminal runs it.
enum AdministratorLaunch {
    /// Writes the script for `item` and opens it in the terminal app chosen in FinderMenu, or in
    /// Terminal if that app can't run scripts.
    static func launch(_ item: URL) throws {
        let script = FileManager.default.temporaryDirectory.appending(path: "FinderMenu-\(UUID().uuidString).command")
        try Data(try scriptText(for: item).utf8).write(to: script, options: .withoutOverwriting)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path(percentEncoded: false))

        let terminal = terminalURL(for: SharedSettings.load())
        let completion = Completion()
        NSWorkspace.shared.open([script], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            completion.finish(error)
        }
        // The helper quits after the request, so it waits until the terminal has the script. The
        // completion handler runs on another queue.
        if completion.wait(seconds: 10), let error = completion.error {
            try? FileManager.default.removeItem(at: script)
            throw error
        }
    }

    /// The script for `item`: for an app, the program inside it, e.g.
    /// `TextEdit.app/Contents/MacOS/TextEdit`, otherwise the file itself.
    static func scriptText(for item: URL) throws -> String {
        let path = item.path(percentEncoded: false)
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: path])
        }
        let executable: URL
        if isDirectory.boolValue {
            guard let url = Bundle(url: item)?.executableURL else {
                throw AdministratorLaunchError.noProgram(item.lastPathComponent)
            }
            executable = url
        } else {
            executable = item
        }
        let command = "sudo -- " + Shell.quote(executable.plainPath)
        return """
            #!/bin/zsh
            rm -f -- "$0"
            cd -- \(Shell.quote(item.deletingLastPathComponent().plainPath)) || exit 1
            print -r -- \(Shell.quote(command))
            \(command)

            """
    }

    /// The terminal app chosen in the settings if it can run `.command` scripts, otherwise
    /// Terminal.
    static func terminalURL(for settings: SharedSettings) -> URL {
        if let chosen = TerminalApp.preferred(in: settings), runsCommandFiles(chosen.url) {
            return chosen.url
        }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: TerminalApp.defaultBundleIdentifier)
            ?? URL(filePath: "/System/Applications/Utilities/Terminal.app")
    }

    /// Whether the app declares that it opens `.command` scripts, as Terminal, iTerm and
    /// WezTerm do.
    static func runsCommandFiles(_ app: URL) -> Bool {
        let types = Bundle(url: app)?.infoDictionary?["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
        return types.contains { type in
            (type["LSItemContentTypes"] as? [String] ?? []).contains("com.apple.terminal.shell-script")
                || (type["CFBundleTypeExtensions"] as? [String] ?? []).contains("command")
        }
    }
}

/// Waits for the completion handler of an `NSWorkspace` call, which runs on another queue.
private final class Completion: @unchecked Sendable {
    private let semaphore = DispatchSemaphore(value: 0)

    /// Set before `finish(_:)` signals, read after `wait(seconds:)` returns.
    private(set) var error: Error?

    func finish(_ error: Error?) {
        self.error = error
        semaphore.signal()
    }

    /// `false` if the handler didn't run in time.
    func wait(seconds: TimeInterval) -> Bool {
        semaphore.wait(timeout: .now() + seconds) == .success
    }
}

enum AdministratorLaunchError: LocalizedError {
    case noProgram(String)

    var errorDescription: String? {
        switch self {
        case .noProgram(let name):
            String(localized: "“\(name)” contains no program to launch.", comment: "Error message; the placeholder is the name of an app")
        }
    }
}
