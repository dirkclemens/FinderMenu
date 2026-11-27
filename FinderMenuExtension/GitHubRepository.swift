import Foundation

/// A repository on github.com, as named in the Git configuration of a local working copy.
///
/// Git keeps the addresses of a working copy's remote repositories in `.git/config`:
///
/// ```
/// [remote "origin"]
///     url = git@github.com:owner/repo.git
/// ```
///
/// Only remotes on github.com count. If there are several, "origin" wins; otherwise the first
/// one in the file. Other hosts, such as GitHub Enterprise servers or host aliases from
/// `~/.ssh/config`, aren't recognized, and `include` and `insteadOf` settings aren't evaluated.
struct GitHubRepository: Hashable, Sendable {
    /// The user or organization the repository belongs to, e.g. `apple`.
    let owner: String

    /// The repository's name without `.git`, e.g. `swift`.
    let name: String

    /// `owner/name`, as GitHub shows it, e.g. `apple/swift`.
    var fullName: String {
        "\(owner)/\(name)"
    }

    /// The repository's page, e.g. `https://github.com/apple/swift`.
    var webURL: URL {
        Self.homepage.appending(components: owner, name)
    }

    /// github.com itself.
    static let homepage = URL(string: "https://github.com")!
}

// MARK: - Remote URLs

extension GitHubRepository {
    /// The repository that a remote's URL points to, or `nil` if it isn't on github.com.
    ///
    /// Understands the forms Git accepts, e.g. `git@github.com:owner/repo.git`,
    /// `https://github.com/owner/repo.git`, `ssh://git@github.com:22/owner/repo` and
    /// `git://github.com/owner/repo`. User names and passwords in the URL are ignored.
    init?(remoteURL: String) {
        let remoteURL = remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let host: Substring
        let path: Substring
        if remoteURL.contains("://") {
            guard let components = URLComponents(string: remoteURL),
                  let scheme = components.scheme?.lowercased(), Self.schemes.contains(scheme),
                  let urlHost = components.host
            else { return nil }
            host = Substring(urlHost)
            path = Substring(components.path)
        } else {
            // The short form "[user@]host:path". If a "/" comes before the first colon, Git
            // takes the URL for a local path instead.
            guard let colon = remoteURL.firstIndex(of: ":"), !remoteURL[..<colon].contains("/") else { return nil }
            let authority = remoteURL[..<colon]
            host = authority.lastIndex(of: "@").map { authority[authority.index(after: $0)...] } ?? authority
            path = remoteURL[remoteURL.index(after: colon)...]
        }
        guard Self.hosts.contains(host.lowercased()) else { return nil }

        let parts = path.split(separator: "/")
        guard parts.count == 2 else { return nil }
        let owner = parts[0]
        var name = parts[1]
        if name.lowercased().hasSuffix(".git") {
            name = name.dropLast(4)
        }
        guard Self.isValidName(owner), Self.isValidName(name) else { return nil }
        self.owner = String(owner)
        self.name = String(name)
    }

    private static let schemes: Set<String> = ["https", "http", "ssh", "git", "git+ssh", "ssh+git"]
    private static let hosts: Set<String> = ["github.com", "www.github.com", "ssh.github.com"]
    private static let nameCharacters = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.")

    /// GitHub names consist of letters, digits, `-`, `_` and `.`; `.` and `..` aren't names.
    private static func isValidName(_ name: Substring) -> Bool {
        !name.isEmpty && name != "." && name != ".." && name.unicodeScalars.allSatisfy(nameCharacters.contains)
    }
}

// MARK: - Git configuration

extension GitHubRepository {
    /// The repository of the preferred remote on github.com in the text of a Git config file:
    /// "origin" if it is on GitHub, otherwise the first remote on GitHub.
    init?(gitConfig text: String) {
        let remotes = GitConfig(text).remoteURLs.compactMap { remote in
            GitHubRepository(remoteURL: remote.url).map { (name: remote.name, repository: $0) }
        }
        guard let preferred = remotes.first(where: { $0.name == "origin" }) ?? remotes.first else { return nil }
        self = preferred.repository
    }

    /// Reads the Git config file at `url`, e.g. `.git/config`.
    init?(gitConfigFile url: URL) {
        guard let text = GitWorkingCopy.readSmallFile(at: url) else { return nil }
        self.init(gitConfig: text)
    }

    /// The repository of the working copy that contains `item`, or `nil` if `item` isn't in a
    /// working copy or the working copy has no remote on github.com.
    init?(containing item: URL) {
        guard let configFile = GitWorkingCopy.configFile(forItemAt: item) else { return nil }
        self.init(gitConfigFile: configFile)
    }
}

/// Finds the Git working copy that a file or folder belongs to.
enum GitWorkingCopy {
    /// The config file of the working copy that contains `item` or is `item`, or `nil` if there
    /// is none.
    ///
    /// Like Git, this looks for `.git` in `item` and then in each folder above it, and stops at
    /// the first one. Usually `.git` is a folder that contains `config`. In linked worktrees and
    /// submodules, `.git` is a file that names the Git folder (`gitdir: …`); a worktree's Git
    /// folder in turn names the main repository's (`commondir`), which holds the config.
    static func configFile(forItemAt item: URL) -> URL? {
        guard let gitDirectory = gitDirectory(forItemAt: item) else { return nil }
        if let commonDirectory = readSmallFile(at: gitDirectory.appending(path: "commondir"))?
            .trimmingCharacters(in: .whitespacesAndNewlines), !commonDirectory.isEmpty {
            return resolve(commonDirectory, relativeTo: gitDirectory).appending(path: "config")
        }
        return gitDirectory.appending(path: "config")
    }

    /// The Git folder of the working copy that contains `item` or is `item`.
    static func gitDirectory(forItemAt item: URL) -> URL? {
        var directory = item.resolvingSymlinksInPath().standardizedFileURL
        while true {
            let dotGit = directory.appending(path: ".git")
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: dotGit.path(percentEncoded: false), isDirectory: &isDirectory) {
                if isDirectory.boolValue {
                    return dotGit
                }
                guard let text = readSmallFile(at: dotGit),
                      let line = text.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir:")
                else { return nil }
                let path = line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces)
                return path.isEmpty ? nil : resolve(path, relativeTo: directory)
            }
            let parent = directory.deletingLastPathComponent()
            let path = directory.path(percentEncoded: false)
            guard path != "/", !path.isEmpty, parent.path(percentEncoded: false) != path else { return nil }
            directory = parent
        }
    }

    /// Finds the config files of many items, such as all items of a selection. Items in the same
    /// folder share the search from that folder upwards, so that large selections stay fast.
    struct Lookup {
        private var configFileByFolder: [String: URL?] = [:]

        /// The same as ``GitWorkingCopy/configFile(forItemAt:)``.
        mutating func configFile(forItemAt item: URL) -> URL? {
            // A symbolic link counts where it points to, as in Git.
            let item = item.resolvingSymlinksInPath()
            if FileManager.default.fileExists(atPath: item.appending(path: ".git").path(percentEncoded: false)) {
                return GitWorkingCopy.configFile(forItemAt: item)
            }
            let folder = item.deletingLastPathComponent()
            let key = folder.path(percentEncoded: false)
            if let configFile = configFileByFolder[key] {
                return configFile
            }
            let configFile = GitWorkingCopy.configFile(forItemAt: folder)
            configFileByFolder[key] = .some(configFile)
            return configFile
        }
    }

    /// The text of a small regular file such as `.git/config`; `nil` if it doesn't exist, can't
    /// be read or is suspiciously large. Reading only regular files also avoids waiting forever
    /// on a named pipe.
    static func readSmallFile(at url: URL) -> String? {
        let url = url.resolvingSymlinksInPath()
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              values.isRegularFile == true, let size = values.fileSize, size <= 1_048_576,
              let data = try? Data(contentsOf: url)
        else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    private static func resolve(_ path: String, relativeTo directory: URL) -> URL {
        let url = path.hasPrefix("/") ? URL(filePath: path) : directory.appending(path: path)
        return url.standardizedFileURL
    }
}

/// The settings in a Git config file such as `.git/config`, read the way Git reads them:
/// `[section]` and `[section "subsection"]` headers, `name = value` lines, comments starting
/// with `#` or `;`, quotes, backslash escapes and lines continued with a backslash. `include`
/// directives aren't followed.
struct GitConfig {
    /// A single setting, e.g. `url` in `[remote "origin"]`.
    struct Entry: Equatable {
        /// The section's name in lowercase, e.g. `remote`.
        let section: String

        /// The subsection's name, which is case-sensitive, e.g. `origin`; `nil` in sections
        /// such as `[core]`.
        let subsection: String?

        /// The setting's name in lowercase, e.g. `url`.
        let name: String

        let value: String
    }

    /// The settings in the order of the file.
    let entries: [Entry]

    init(_ text: String) {
        var parser = GitConfigParser(text)
        entries = parser.parse()
    }

    /// The URLs of the remotes in the order of the file, e.g.
    /// `("origin", "git@github.com:owner/repo.git")`.
    var remoteURLs: [(name: String, url: String)] {
        entries.compactMap { entry in
            guard entry.section == "remote", entry.name == "url", let name = entry.subsection else { return nil }
            return (name, entry.value)
        }
    }
}

/// Reads a Git config file character by character, following Git's own parser (`config.c`),
/// but skips lines it can't read instead of rejecting the whole file.
private struct GitConfigParser {
    private let characters: [Character]
    private var index = 0
    private var section: String?
    private var subsection: String?
    private var entries: [GitConfig.Entry] = []

    init(_ text: String) {
        characters = Array(text)
    }

    private var current: Character? {
        index < characters.count ? characters[index] : nil
    }

    mutating func parse() -> [GitConfig.Entry] {
        while let character = current {
            if character == "#" || character == ";" {
                skipLine()
            } else if character == "[" {
                index += 1
                if !parseSectionHeader() {
                    // Settings of a section whose name can't be read are skipped.
                    section = nil
                    skipLine()
                }
            } else if character.isASCII && character.isLetter {
                parseEntry()
            } else if character.isWhitespace {
                index += 1
            } else {
                skipLine()
            }
        }
        return entries
    }

    /// Reads `section]`, `section "subsection"]` or the old form `section.subsection]` after `[`.
    private mutating func parseSectionHeader() -> Bool {
        var name = ""
        while let character = current, character.isASCII,
              character.isLetter || character.isNumber || character == "-" || character == "." {
            name.append(character)
            index += 1
        }
        guard !name.isEmpty else { return false }

        var subsection: String?
        if current == " " || current == "\t" {
            skipSpaces()
            guard current == "\"" else { return false }
            index += 1
            var value = ""
            while let character = current, character != "\"" {
                guard !character.isNewline else { return false }
                if character == "\\" {
                    index += 1
                    guard let escaped = current, !escaped.isNewline else { return false }
                    value.append(escaped)
                } else {
                    value.append(character)
                }
                index += 1
            }
            guard current == "\"" else { return false }
            index += 1
            subsection = value
        } else if let dot = name.firstIndex(of: ".") {
            // In the old form, the subsection follows the first dot and ignores case.
            subsection = name[name.index(after: dot)...].lowercased()
            name = String(name[..<dot])
        }

        guard current == "]" else { return false }
        index += 1
        section = name.lowercased()
        self.subsection = subsection
        return true
    }

    /// Reads `name = value`, or just `name`, which Git takes for `true`.
    private mutating func parseEntry() {
        var name = ""
        while let character = current, character.isASCII, character.isLetter || character.isNumber || character == "-" {
            name.append(character)
            index += 1
        }
        skipSpaces()

        var value = "true"
        if current == "=" {
            index += 1
            value = parseValue()
        } else if let character = current, !character.isNewline, character != "#", character != ";" {
            skipLine()
            return
        }
        if let section {
            entries.append(GitConfig.Entry(section: section, subsection: subsection, name: name.lowercased(), value: value))
        }
    }

    /// Reads a value up to the end of the line. Spaces at both ends and comments are dropped,
    /// quoted text is kept as it is, escapes are resolved, and a backslash at the end of a line
    /// continues the value on the next line.
    private mutating func parseValue() -> String {
        var value = ""
        var spaces = ""
        var isQuoted = false
        while let character = current, !character.isNewline {
            index += 1
            if !isQuoted, character == "#" || character == ";" {
                skipLine()
                break
            }
            if !isQuoted, character == " " || character == "\t" {
                if !value.isEmpty {
                    spaces.append(character)
                }
                continue
            }
            value += spaces
            spaces = ""
            switch character {
            case "\"":
                isQuoted.toggle()
            case "\\":
                guard let escaped = current else { break }
                index += 1
                switch escaped {
                case "n": value.append("\n")
                case "t": value.append("\t")
                case "b": value.append("\u{8}")
                default:
                    if !escaped.isNewline {
                        value.append(escaped)
                    }
                }
            default:
                value.append(character)
            }
        }
        return value
    }

    private mutating func skipSpaces() {
        while current == " " || current == "\t" {
            index += 1
        }
    }

    private mutating func skipLine() {
        while let character = current {
            index += 1
            if character.isNewline {
                break
            }
        }
    }
}
