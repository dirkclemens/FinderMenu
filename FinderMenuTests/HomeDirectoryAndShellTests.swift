import Foundation
import Testing

@Suite("HomeDirectory")
struct HomeDirectoryTests {
    @Test("Outside the sandbox the home folder is the real one")
    func realHomeFolder() {
        #expect(HomeDirectory.path == NSHomeDirectory())
    }

    @Test("Contains the home folder and what is inside, but not neighbors with the same start")
    func contains() {
        #expect(HomeDirectory.contains("/Users/test", home: "/Users/test"))
        #expect(HomeDirectory.contains("/Users/test/a", home: "/Users/test"))
        #expect(!HomeDirectory.contains("/Users/tester/a", home: "/Users/test"))
        #expect(!HomeDirectory.contains("/Users", home: "/Users/test"))
    }

    @Test("Abbreviates with ~")
    func abbreviate() {
        #expect(HomeDirectory.abbreviate("/Users/test", home: "/Users/test") == "~")
        #expect(HomeDirectory.abbreviate("/Users/test/Documents/a b.txt", home: "/Users/test") == "~/Documents/a b.txt")
        #expect(HomeDirectory.abbreviate("/Volumes/X/a", home: "/Users/test") == "/Volumes/X/a")
        #expect(HomeDirectory.abbreviate("/Users/tester/a", home: "/Users/test") == "/Users/tester/a")
    }
}

/// Values that shells treat specially.
private let awkwardValues = [
    "/Users/name/My Files/Report.pdf", "it's", "a\"b", "$HOME", "`ls`", "a\\b", "!bang", "*?[]{}", "Ärger ü",
    "emoji 😀", "new\nline", "tab\there", "~tilde", "=equals", "a;b|c&d", "(x)", "#hash", "%percent", "a'b'c'",
]

@Suite("Shell")
struct ShellTests {
    @Test("Quotes only what needs quotes")
    func quote() {
        #expect(Shell.quote("/Users/name/Documents/v1.2_final-x+y,z:a@b") == "/Users/name/Documents/v1.2_final-x+y,z:a@b")
        #expect(Shell.quote("/Users/name/My Files") == "'/Users/name/My Files'")
        #expect(Shell.quote("it's") == #"'it'\''s'"#)
        #expect(Shell.quote("") == "''")
        #expect(Shell.quote("~x") == "'~x'")
    }

    @Test("zsh and bash read quoted values back unchanged", arguments: awkwardValues, ["/bin/zsh", "/bin/bash"])
    func roundTrip(value: String, shell: String) throws {
        let options = shell.hasSuffix("zsh") ? ["-f", "-c"] : ["-c"]
        let output = try runProcess(shell, options + ["printf %s " + Shell.quote(value)])
        #expect(output.status == 0)
        #expect(output.standardOutput == value)
    }
}
