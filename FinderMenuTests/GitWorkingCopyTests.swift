import AppKit
import FinderSync
import Testing

/// Git working copies as Git creates them, written by hand.
final class SampleRepositories {
    let root: TemporaryFolder

    init() throws {
        root = try TemporaryFolder()
        try root.makeFile("main/.git/config", contents: "[remote \"origin\"]\n\turl = git@github.com:owner/main.git\n")
        try root.makeFile("main/Sources/App/File.swift")
        // A linked worktree of “main”: .git is a file, and the config lies in the main repository.
        try root.makeFile("feature/.git", contents: "gitdir: \(root.path)/main/.git/worktrees/feature\n")
        try root.makeFile("main/.git/worktrees/feature/commondir", contents: "../..\n")
        try root.makeFile("feature/README.md")
        // A submodule with its own remote; its Git folder lies in .git/modules of the parent.
        try root.makeFile("main/Vendor/Lib/.git", contents: "gitdir: ../../.git/modules/Vendor/Lib\n")
        try root.makeFile("main/.git/modules/Vendor/Lib/config", contents: "[remote \"origin\"]\n\turl = https://github.com/other/lib.git\n")
        try root.makeFile("main/Vendor/Lib/lib.c")
        // A working copy without remote inside “main”: the inner one counts.
        try root.makeFile("main/Scratch/.git/config", contents: "[core]\n\tbare = false\n")
        try root.makeFolder("main/Scratch/Notes")
        try root.makeFile("second/.git/config", contents: "[remote \"origin\"]\n\turl = https://github.com/owner/second\n")
        try root.makeFile("third/.git/config", contents: "[remote \"origin\"]\n\turl = git@gitlab.com:owner/third.git\n")
        try root.makeFile("broken/.git", contents: "not a gitfile\n")
        try root.makeFolder("plain/Folder")
        // A named pipe would block whoever reads it.
        try root.makeFolder("fifo/.git")
        guard mkfifo(root.item("fifo/.git/config").path(percentEncoded: false), 0o644) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        try root.makeLink("Link to App", to: root.path + "/main/Sources/App")
    }

    func item(_ path: String) -> URL {
        root.item(path)
    }

    func select(_ paths: String...) -> FinderSelection {
        FinderSelection(urls: paths.map(item))
    }

    /// The repository on GitHub that the item at `path` belongs to.
    func repository(_ path: String) -> String? {
        GitHubRepository(containing: item(path))?.fullName
    }
}

@Suite("GitHub: finding the working copy")
struct GitWorkingCopyTests {
    let repositories: SampleRepositories

    init() throws {
        repositories = try SampleRepositories()
    }

    @Test("Items in a working copy, the .git folder and missing items")
    func mainRepository() {
        for path in ["main/", "main/Sources/App/File.swift", "main/Sources/", "main/.git/", "main/.git/config", "main/gibtsnicht.txt"] {
            #expect(repositories.repository(path) == "owner/main", "\(path)")
        }
    }

    @Test("Worktrees, submodules and working copies inside others")
    func specialWorkingCopies() {
        #expect(repositories.repository("feature/README.md") == "owner/main")
        #expect(repositories.repository("main/Vendor/Lib/lib.c") == "other/lib")
        #expect(repositories.repository("main/Vendor/Lib/") == "other/lib")
        #expect(repositories.repository("main/Vendor/") == "owner/main")
        #expect(repositories.repository("main/Scratch/Notes/") == nil)
        #expect(repositories.repository("second/") == "owner/second")
        #expect(repositories.repository("Link to App") == "owner/main")
    }

    @Test("No repository on GitHub")
    func noRepository() {
        #expect(repositories.repository("third/") == nil)
        #expect(repositories.repository("broken/") == nil)
        #expect(repositories.repository("plain/Folder/") == nil)
        #expect(repositories.repository("fifo/") == nil)
        #expect(GitHubRepository(containing: URL(filePath: "/")) == nil)
        #expect(GitHubRepository(containing: URL(filePath: "/System/Library/")) == nil)
    }

    @Test("A worktree reads the config of the main repository")
    func worktreeConfig() {
        let configFile = GitWorkingCopy.configFile(forItemAt: repositories.item("feature/"))
        #expect(configFile?.resolvingSymlinksInPath().path(percentEncoded: false) == repositories.item("main/.git/config").resolvingSymlinksInPath().path(percentEncoded: false))
    }

    @Test("The lookup with cache finds the same as without, in any order")
    func cachedLookup() {
        let paths = [
            "main/", "main/Sources/App/File.swift", "main/Sources/", "main/.git/", "main/.git/config", "main/gibtsnicht.txt",
            "feature/README.md", "feature/", "main/Vendor/Lib/lib.c", "main/Vendor/Lib/", "main/Vendor/", "main/Scratch/Notes/",
            "main/Scratch/", "second/", "third/", "broken/", "plain/Folder/", "fifo/", "Link to App", "Link to App/File.swift",
        ]
        func resolvedPath(_ url: URL?) -> String? {
            url?.resolvingSymlinksInPath().path(percentEncoded: false)
        }
        for order in [paths, paths.reversed()] {
            var lookup = GitWorkingCopy.Lookup()
            let cached = order.map { resolvedPath(lookup.configFile(forItemAt: repositories.item($0))) }
            let direct = order.map { resolvedPath(GitWorkingCopy.configFile(forItemAt: repositories.item($0))) }
            #expect(cached == direct, "\(order[0]) first")
        }
        var lookup = GitWorkingCopy.Lookup()
        #expect(lookup.configFile(forItemAt: URL(filePath: "/")) == nil)
    }

    @Test("Open on GitHub: offered if all items are in repositories on GitHub")
    func action() {
        let action = OpenOnGitHubAction()
        #expect(action.isAvailable(for: repositories.select("main/")))
        #expect(action.title(for: repositories.select("main/")) == "Open “owner/main” on GitHub")
        #expect(action.title(for: repositories.select("main/Sources/App/File.swift", "main/Sources/")) == "Open “owner/main” on GitHub")
        #expect(action.title(for: repositories.select("feature/README.md", "main/")) == "Open “owner/main” on GitHub")
        #expect(action.title(for: repositories.select("main/", "second/", "main/Vendor/Lib/")) == "Open 3 Repositories on GitHub")
        #expect(OpenOnGitHubAction.repositories(for: repositories.select("second/", "main/", "main/Sources/")).map(\.webURL.absoluteString)
            == ["https://github.com/owner/second", "https://github.com/owner/main"])
        #expect(!action.isAvailable(for: repositories.select("main/", "plain/Folder/")))
        #expect(!action.isAvailable(for: repositories.select("third/")))
        #expect(!action.isAvailable(for: FinderSelection(urls: [])))
        #expect(!action.isAvailable(for: FinderSelection(urls: [URL(filePath: "/")])))
        #expect(action.image(for: repositories.select("main/"))?.size == NSSize(width: 16, height: 16))
    }

    @MainActor
    @Test("Menus in a working copy")
    func menus() {
        #expect(describe(buildMenu(for: repositories.select("main/Sources/"))) == [
            ExpectedMenu.openInTerminal, "Open “owner/main” on GitHub", ExpectedMenu.newWindow, "---", ExpectedMenu.newFile,
            "Make Symbolic Link", ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.folderPermissions, "---", "Copy Path",
            "Copy Folder Name", "More Copy Options > Copy Path for Terminal | Copy “cd” Command | --- | Copy Markdown Link",
        ])
        let fileMenuEnd = [
            "Make Symbolic Link", ExpectedMenu.copyTo, ExpectedMenu.moveTo, ExpectedMenu.filePermissions, "---", "Copy Path",
            "Copy File Name", "More Copy Options > Copy File Name Without Extension | --- | Copy Path for Terminal | --- | Copy Markdown Link",
        ]
        #expect(describe(buildMenu(for: repositories.select("main/Sources/App/File.swift"))) == ["Open “owner/main” on GitHub", "---"] + fileMenuEnd)
        var settings = SharedSettings()
        settings.setVisible(false, for: .openOnGitHub)
        #expect(describe(buildMenu(for: repositories.select("main/Sources/App/File.swift"), settings: settings)) == fileMenuEnd)
        for kind in allMenuKinds {
            let selection = repositories.select("main/", "second/")
            let item = allItems(of: buildMenu(for: selection, kind: kind)).first { MenuItemTag(rawValue: $0.tag)?.function == .openOnGitHub }
            #expect(item?.title == "Open 2 Repositories on GitHub")
            #expect(item.flatMap { MenuItemTag(rawValue: $0.tag)?.menuKind } == kind)
            #expect(item?.image != nil)
        }
    }

    @Test("2000 selected files stay fast, because the lookup caches folders")
    func manyFiles() throws {
        let urls = try (0..<2000).map { try repositories.root.makeFile("main/Many/f\($0).txt") }
        let selection = FinderSelection(urls: urls)
        let action = OpenOnGitHubAction()
        var isAvailable = false
        var title = ""
        let duration = ContinuousClock().measure {
            isAvailable = action.isAvailable(for: selection)
            title = action.title(for: selection)
        }
        #expect(isAvailable)
        #expect(title == "Open “owner/main” on GitHub")
        // About 50 ms in a debug build; the limit leaves room for a busy Mac.
        #expect(duration < .seconds(1))
    }
}

/// Whether git can run without asking to install the command line tools.
private let gitIsInstalled: Bool = {
    guard let output = try? runProcess("/usr/bin/xcode-select", ["-p"]), output.status == 0 else { return false }
    let developerDirectory = output.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)
    return FileManager.default.isExecutableFile(atPath: developerDirectory + "/usr/bin/git")
}()

@Suite("GitHub: comparison with Git")
struct GitComparisonTests {
    /// Runs git without the user's and the system's Git settings.
    private func git(_ arguments: [String]) throws -> ProcessOutput {
        try runProcess("/usr/bin/git", [
            "-c", "user.name=FinderMenu Tests", "-c", "user.email=tests@example.com",
            "-c", "init.defaultBranch=main", "-c", "protocol.file.allow=always",
        ] + arguments, environment: ["GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "GIT_TERMINAL_PROMPT": "0"])
    }

    /// The repository on GitHub that Git itself names for `folder`: the remote “origin” if it's
    /// on GitHub, otherwise the first remote on GitHub.
    private func repositoryAccordingToGit(in folder: URL) throws -> GitHubRepository? {
        let output = try git(["-C", folder.path(percentEncoded: false), "config", "--get-regexp", #"^remote\..*\.url$"#])
        let remotes = output.standardOutput.split(separator: "\n").compactMap { line -> (name: String, repository: GitHubRepository)? in
            guard let space = line.firstIndex(of: " ") else { return nil }
            let name = String(line[..<space].dropFirst("remote.".count).dropLast(".url".count))
            return GitHubRepository(remoteURL: String(line[line.index(after: space)...])).map { (name, $0) }
        }
        return (remotes.first { $0.name == "origin" } ?? remotes.first)?.repository
    }

    @Test("Working copies that Git created: FinderMenu finds what Git reads", .enabled(if: gitIsInstalled))
    func comparison() throws {
        let folder = try TemporaryFolder()
        let root = folder.path
        for command in [
            ["init", "-q", "\(root)/main"],
            ["-C", "\(root)/main", "remote", "add", "origin", "git@github.com:owner/main.git"],
            ["-C", "\(root)/main", "remote", "add", "upstream", "https://github.com/original/main.git"],
            ["-C", "\(root)/main", "commit", "-q", "--allow-empty", "-m", "Start"],
            ["-C", "\(root)/main", "worktree", "add", "-q", "\(root)/feature"],
            ["init", "-q", "\(root)/lib"],
            ["-C", "\(root)/lib", "commit", "-q", "--allow-empty", "-m", "Start"],
            ["-C", "\(root)/main", "submodule", "add", "-q", "\(root)/lib", "Vendor/Lib"],
            ["-C", "\(root)/main/Vendor/Lib", "remote", "set-url", "origin", "https://github.com/other/lib.git"],
            ["init", "-q", "\(root)/plain"],
            ["init", "-q", "\(root)/mirror"],
            ["-C", "\(root)/mirror", "remote", "add", "origin", "git@gitlab.com:me/mirror.git"],
            ["-C", "\(root)/mirror", "remote", "add", "github", "https://github.com/me/mirror"],
        ] {
            let output = try git(command)
            try #require(output.status == 0, "git \(command.joined(separator: " "))")
        }
        try folder.makeFolder("main/Sources")

        let expected: [(path: String, repository: String?)] = [
            ("main", "owner/main"), ("main/Sources", "owner/main"), ("main/Vendor", "owner/main"),
            ("main/Vendor/Lib", "other/lib"), ("feature", "owner/main"), ("plain", nil), ("mirror", "me/mirror"),
        ]
        for (path, repository) in expected {
            let item = folder.item(path + "/")
            let found = GitHubRepository(containing: item)
            #expect(found == (try repositoryAccordingToGit(in: item)), "\(path)")
            #expect(found?.fullName == repository, "\(path)")
        }
    }
}
