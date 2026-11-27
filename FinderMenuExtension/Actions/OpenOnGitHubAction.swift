import AppKit
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "OpenOnGitHubAction")

/// Opens the page of the selected items' repository on github.com in the default browser, e.g.
/// `https://github.com/owner/repo`. Only offered if every selected item lies in a Git working
/// copy whose remote is on github.com (see ``GitHubRepository``). That includes the working
/// copy's own folder and the folder shown in a Finder window when its background is
/// right-clicked. Items from several repositories open one page each.
///
/// Finding the repository reads the working copy's `.git/config`. The sandbox only allows that
/// through the temporary exception in `FinderMenuExtension.entitlements`.
struct OpenOnGitHubAction: FinderAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        !Self.repositories(for: selection).isEmpty
    }

    func title(for selection: FinderSelection) -> String {
        let repositories = Self.repositories(for: selection)
        if let repository = repositories.first, repositories.count == 1 {
            return String(localized: "Open “\(repository.fullName)” on GitHub", comment: "Context menu item; the placeholder is a repository on github.com, written as owner/name")
        } else {
            return String(localized: "Open \(repositories.count) Repositories on GitHub", comment: "Context menu item, items from several repositories on github.com selected")
        }
    }

    /// The icon of the default browser, which opens the page.
    func image(for selection: FinderSelection) -> NSImage? {
        guard let browser = NSWorkspace.shared.urlForApplication(toOpen: GitHubRepository.homepage) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: browser.path(percentEncoded: false))
        icon.size = NSSize(width: 16, height: 16)
        return icon
    }

    func perform(on selection: FinderSelection) {
        for repository in Self.repositories(for: selection) {
            NSWorkspace.shared.open(repository.webURL, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if let error {
                    logger.error("Could not open the page of \(repository.fullName): \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    /// The repositories on github.com that the selected items belong to, each once and in the
    /// order of the selection; empty if any of the items doesn't belong to one.
    static func repositories(for selection: FinderSelection) -> [GitHubRepository] {
        var repositories: [GitHubRepository] = []
        var lookup = GitWorkingCopy.Lookup()
        // Items of the same working copy share its config file, which is read only once.
        var repositoryByConfigFile: [String: GitHubRepository] = [:]
        for item in selection.items {
            guard let configFile = lookup.configFile(forItemAt: item.url) else { return [] }
            let key = configFile.path(percentEncoded: false)
            guard let repository = repositoryByConfigFile[key] ?? GitHubRepository(gitConfigFile: configFile) else { return [] }
            repositoryByConfigFile[key] = repository
            if !repositories.contains(repository) {
                repositories.append(repository)
            }
        }
        return repositories
    }
}
