import AppKit
import os

/// Runs the requests that the Finder extension puts into ``HelperRequestQueue``, outside the App
/// Sandbox, and quits when none are left. The FinderMenu app also starts it, to check whether it
/// may control Finder (``FinderPermission``). ``HelperRequest`` explains why the extension doesn't
/// change files itself.
///
/// The helper lives in `FinderMenu.app/Contents/Helpers` and is an agent app (`LSUIElement`):
/// it has no Dock icon and only shows a window when a function fails.
@main
enum FinderMenuHelper {
    private static let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "Helper")

    @MainActor static func main() {
        // The FinderMenu app starts the helper to check its permission to control Finder.
        do {
            try FinderPermission.runRequest()
        } catch {
            logger.error("Could not save the permission to control Finder: \(error.localizedDescription, privacy: .public)")
        }
        while let request = HelperRequestQueue.shared.takeNext() {
            logger.info("Running \(request.function.rawValue, privacy: .public) for \(request.paths.count) item(s)")
            do {
                let results = try HelperOperations.run(request) { function, folder, suggestion in
                    NameDialog.ask(title: String(localized: function.name), folder: folder, suggestion: suggestion)
                }
                if !results.isEmpty {
                    NSWorkspace.shared.activateFileViewerSelecting(results)
                }
            } catch {
                logger.error("\(request.function.rawValue, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
                ErrorAlert.show(error, for: request.function)
            }
        }
    }
}
