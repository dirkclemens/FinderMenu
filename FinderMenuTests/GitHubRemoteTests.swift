import Foundation
import Testing

/// Remote URLs and the repository on github.com they belong to; `nil` for remotes elsewhere and
/// for URLs that can't be read.
private let remoteURLs: [(remote: String, repository: String?)] = [
    ("git@github.com:owner/repo.git", "owner/repo"),
    ("git@github.com:owner/repo", "owner/repo"),
    ("git@github.com:/owner/repo.git", "owner/repo"),
    ("github.com:owner/repo.git", "owner/repo"),
    ("org-123@github.com:owner/repo.git", "owner/repo"),
    ("https://github.com/owner/repo.git", "owner/repo"),
    ("https://github.com/owner/repo", "owner/repo"),
    ("https://github.com/owner/repo/", "owner/repo"),
    ("http://github.com/owner/repo.git", "owner/repo"),
    ("https://user:ghp_fake@github.com/owner/repo.git", "owner/repo"),
    ("https://www.github.com/owner/repo", "owner/repo"),
    ("ssh://git@github.com/owner/repo.git", "owner/repo"),
    ("ssh://git@github.com:22/owner/repo.git", "owner/repo"),
    ("ssh://git@ssh.github.com:443/owner/repo.git", "owner/repo"),
    ("git://github.com/owner/repo.git", "owner/repo"),
    ("git+ssh://git@github.com/owner/repo.git", "owner/repo"),
    ("HTTPS://GitHub.COM/Owner/Repo.GIT", "Owner/Repo"),
    ("  git@github.com:owner/repo.git \n", "owner/repo"),
    ("git@github.com:my-org/my.repo_name-2.git", "my-org/my.repo_name-2"),
    ("git@github.com:octocat_acme/repo.git", "octocat_acme/repo"),
    ("https://github.com/owner/repo.git?ref=x#y", "owner/repo"),
    ("git@gitlab.com:owner/repo.git", nil),
    ("https://github.example.com/owner/repo.git", nil),
    ("https://notgithub.com/owner/repo", nil),
    ("https://github.com.evil.example/owner/repo", nil),
    ("https://evil.example/github.com/owner/repo", nil),
    ("https://gist.github.com/abc123.git", nil),
    ("git@github-work:owner/repo.git", nil),
    ("file:///Users/name/repo.git", nil),
    ("/Users/name/repos/github.com:owner/repo.git", nil),
    ("../github.com/owner/repo", nil),
    ("ftp://github.com/owner/repo", nil),
    ("git@github.com:owner/repo/extra.git", nil),
    ("git@github.com:owner.git", nil),
    ("https://github.com/owner", nil),
    ("https://github.com/", nil),
    ("git@github.com:owner/..", nil),
    ("git@github.com:owner/.git", nil),
    ("git@github.com:own er/repo", nil),
    ("git@github.com:owner/re%po", nil),
    ("git@github.com:owner/repö", nil),
    ("", nil),
]

@Suite("GitHub remotes and Git config files")
struct GitHubRemoteTests {
    @Test("Remote URLs", arguments: remoteURLs)
    func remoteURL(remote: String, repository: String?) {
        #expect(GitHubRepository(remoteURL: remote)?.fullName == repository)
    }

    @Test("The web address has no credentials and keeps dots")
    func webURL() {
        #expect(GitHubRepository(remoteURL: "git@github.com:owner/repo.git")?.webURL.absoluteString == "https://github.com/owner/repo")
        #expect(GitHubRepository(remoteURL: "https://user:ghp_fake@github.com/owner/repo.git")?.webURL.absoluteString == "https://github.com/owner/repo")
        #expect(GitHubRepository(remoteURL: "git@github.com:a/b.c.git")?.webURL.absoluteString == "https://github.com/a/b.c")
    }

    private func repository(inConfig text: String) -> String? {
        GitHubRepository(gitConfig: text)?.fullName
    }

    @Test("A typical config file")
    func typicalConfig() {
        let config = """
            [core]
            \trepositoryformatversion = 0
            \tfilemode = true
            \tbare = false
            \tlogallrefupdates = true
            \tignorecase = true
            \tprecomposeunicode = true
            [remote "origin"]
            \turl = git@github.com:owner/repo.git
            \tfetch = +refs/heads/*:refs/remotes/origin/*
            [branch "main"]
            \tremote = origin
            \tmerge = refs/heads/main
            """
        #expect(repository(inConfig: config) == "owner/repo")
        #expect(GitConfig(config).remoteURLs.map { "\($0.name)=\($0.url)" } == ["origin=git@github.com:owner/repo.git"])
        #expect(GitConfig(config).entries.count == 10)
    }

    @Test("origin wins; otherwise the first remote on GitHub")
    func choosingTheRemote() {
        #expect(repository(inConfig: """
            [remote "upstream"]
                url = https://github.com/original/repo.git
            [remote "origin"]
                url = git@github.com:me/repo.git
            """) == "me/repo")
        #expect(repository(inConfig: """
            [remote "origin"]
                url = git@gitlab.com:me/repo.git
            [remote "mirror"]
                url = https://bitbucket.org/me/repo.git
            [remote "github"]
                url = https://github.com/me/repo.git
            [remote "fork"]
                url = https://github.com/other/repo.git
            """) == "me/repo")
    }

    @Test("Only remote URLs count")
    func onlyRemoteURLs() {
        #expect(repository(inConfig: "[core]\n\tbare = false\n") == nil)
        #expect(repository(inConfig: "") == nil)
        #expect(repository(inConfig: "[remote \"origin\"]\n\tpushurl = git@github.com:a/b.git\n") == nil)
        #expect(repository(inConfig: """
            [submodule "lib"]
            \turl = git@github.com:other/lib.git
            [remote "origin"]
            \turl = /srv/git/repo.git
            """) == nil)
        #expect(repository(inConfig: "url = git@github.com:a/b.git\n") == nil)
    }

    @Test("Syntax: case, old section names, comments, quotes and spaces")
    func syntax() {
        #expect(repository(inConfig: "[Remote \"origin\"]\n\tURL = git@github.com:a/b.git\n") == "a/b")
        #expect(repository(inConfig: """
            [remote "Origin"]
            \turl = git@github.com:a/first.git
            [remote "origin"]
            \turl = git@github.com:a/second.git
            """) == "a/second")
        #expect(repository(inConfig: "[remote.origin]\n\turl = git@github.com:a/b.git\n") == "a/b")
        #expect(repository(inConfig: """
            # [remote "origin"]
            ; url = git@github.com:wrong/one.git
            [remote "origin"] # comment
            \turl = git@github.com:a/b.git ; trailing comment
            """) == "a/b")
        #expect(GitConfig("[remote \"o\"]\n\turl = \"https://github.com/a/b.git#x\"\n").remoteURLs.first?.url == "https://github.com/a/b.git#x")
        #expect(GitConfig("[remote \"o\"]\nurl=git@github.com:a/b.git\n  url   =   x  y  \n").remoteURLs.map(\.url) == ["git@github.com:a/b.git", "x  y"])
        #expect(repository(inConfig: "[remote \"origin\"] url = git@github.com:a/b.git") == "a/b")
        #expect(repository(inConfig: "[remote \"origin\"]\r\n\turl = git@github.com:a/b.git\r\n") == "a/b")
    }

    @Test("Continued lines, escapes and broken headers")
    func escapes() {
        #expect(GitConfig("[remote \"o\"]\n\turl = https://github.com/\\\na/b.git\n").remoteURLs.first?.url == "https://github.com/a/b.git")
        #expect(GitConfig("[remote \"a\\\"b\"]\n\turl = x\\ty\\\\z\n").remoteURLs.map { "\($0.name)|\($0.url)" } == ["a\"b|x\ty\\z"])
        #expect(repository(inConfig: """
            [remote "origin
            \turl = git@github.com:wrong/one.git
            [remote "fork"]
            \turl = git@github.com:a/b.git
            """) == "a/b")
        #expect(GitConfig("[core]\n\tbare\n").entries.first?.value == "true")
    }
}
