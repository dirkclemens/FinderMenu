import Foundation
import Testing

/// Tests that create files and check their permissions.
///
/// They run one after the other: to make a file executable, `PermissionChanges` reads the umask
/// by setting it to 0 for a moment. A file that another of these tests creates in that moment
/// would get other permissions.
@Suite(.serialized)
struct FilePermissionTests {}

/// The umask of the tests, usually `0o022`.
func currentUmask() -> Int {
    let mask = umask(0)
    umask(mask)
    return Int(mask)
}

@Suite("Calculating permissions")
struct PermissionCalculationTests {
    @Test("Setting the access of a class")
    func settingAccess() {
        #expect(Permissions.mode(0o644, setting: .readOnly, for: .owner, isDirectory: false) == 0o444)
        #expect(Permissions.mode(0o644, setting: .noAccess, for: .owner, isDirectory: false) == 0o044)
        #expect(Permissions.mode(0o644, setting: .readWrite, for: .group, isDirectory: false) == 0o664)
        #expect(Permissions.mode(0o644, setting: .noAccess, for: .everyone, isDirectory: false) == 0o640)
        // Files keep their execute bit unless they lose all access.
        #expect(Permissions.mode(0o755, setting: .readOnly, for: .owner, isDirectory: false) == 0o555)
        #expect(Permissions.mode(0o755, setting: .noAccess, for: .owner, isDirectory: false) == 0o055)
        // Folders get the execute bit with read access, as in Finder.
        #expect(Permissions.mode(0o755, setting: .readOnly, for: .owner, isDirectory: true) == 0o555)
        #expect(Permissions.mode(0o755, setting: .readWrite, for: .group, isDirectory: true) == 0o775)
        #expect(Permissions.mode(0o700, setting: .readOnly, for: .group, isDirectory: true) == 0o750)
        #expect(Permissions.mode(0o4755, setting: .readOnly, for: .owner, isDirectory: false) == 0o4555)
    }

    @Test("Reading the access of a class")
    func readingAccess() {
        #expect(Permissions.access(in: 0o644, for: .owner, isDirectory: false) == .readWrite)
        #expect(Permissions.access(in: 0o644, for: .group, isDirectory: false) == .readOnly)
        #expect(Permissions.access(in: 0o755, for: .owner, isDirectory: false) == .readWrite)
        #expect(Permissions.access(in: 0o755, for: .everyone, isDirectory: true) == .readOnly)
        #expect(Permissions.access(in: 0o600, for: .everyone, isDirectory: false) == .noAccess)
        // Combinations that Finder doesn't offer
        #expect(Permissions.access(in: 0o744, for: .everyone, isDirectory: true) == nil)
        #expect(Permissions.access(in: 0o200, for: .owner, isDirectory: false) == nil)
        #expect(Permissions.access(in: 0o100, for: .owner, isDirectory: false) == nil)
    }

    @Test("chmod +x follows the umask, chmod -x removes all execute bits")
    func executable() {
        #expect(Permissions.makingExecutable(0o644, umask: 0o022) == 0o755)
        #expect(Permissions.makingExecutable(0o644, umask: 0o077) == 0o744)
        #expect(Permissions.removingExecutable(0o755) == 0o644)
        #expect(MenuFunction.allCases.filter { $0.permissionChange != nil }.count == 9)
    }
}

extension FilePermissionTests {
    @Suite("Permissions submenu")
    struct PermissionTests {
        let items: SampleItems

        init() throws {
            items = try SampleItems()
        }

        private func runHelper(_ function: MenuFunction, _ urls: URL...) throws {
            _ = try HelperOperations.run(HelperRequest(function: function, paths: urls.map(\.plainPath)))
        }

        private func mode(_ url: URL) -> Int? {
            FinderItem(url: url).permissions
        }

        @Test("Offered for own items only")
        func availability() {
            let action = PermissionAction(function: .ownerReadWrite)
            #expect(action.isAvailable(for: select(items.pdf, items.folder, items.package)))
            #expect(!action.isAvailable(for: select(URL(filePath: "/System/Library/CoreServices/Finder.app"))))
            #expect(!action.isAvailable(for: select(items.pdf, URL(filePath: "/etc/hosts"))))
            #expect(!action.isAvailable(for: select(items.homePDF)))
            #expect([MenuFunction.groupReadWrite, .groupReadOnly, .groupNoAccess].map { PermissionAction(function: $0).title(for: select(items.pdf)) }
                == ["Read & Write", "Read Only", "No Access"])
        }

        @Test("The circles show the current level")
        func currentLevel() {
            let file: [MenuFunction] = [.ownerReadWrite, .ownerReadOnly, .groupReadOnly, .groupReadWrite, .everyoneReadOnly, .everyoneNoAccess]
            #expect(file.map { PermissionAction(function: $0).isCurrentLevel(of: select(items.pdf)) } == [true, false, true, false, true, false])
            let folder: [MenuFunction] = [.ownerReadWrite, .groupReadOnly, .everyoneReadOnly]
            #expect(folder.map { PermissionAction(function: $0).isCurrentLevel(of: select(items.folder)) } == [true, true, true])
            #expect(!PermissionAction(function: .ownerReadWrite).isCurrentLevel(of: select()))
        }

        @Test("Make Executable: only for files, depending on their execute bit")
        func executableAvailability() {
            let make = ExecutableAction(function: .makeExecutable)
            let remove = ExecutableAction(function: .removeExecutable)
            #expect(make.isAvailable(for: select(items.pdf)))
            #expect(!remove.isAvailable(for: select(items.pdf)))
            #expect(!make.isAvailable(for: select(items.folder)) && !remove.isAvailable(for: select(items.folder)))
            #expect(!make.isAvailable(for: select(items.package)))
            #expect(make.title(for: select(items.pdf)) == "Make Executable (chmod +x)")
            #expect(remove.title(for: select(items.pdf)) == "Make Not Executable (chmod -x)")
            #expect(!make.activatesHelper && !PermissionAction(function: .ownerReadOnly).activatesHelper)
        }

        @Test("A script that the helper makes executable runs and has no quarantine")
        func makeExecutable() throws {
            let script = try items.root.makeFile("script.sh", contents: "#!/bin/sh\necho ran\n", permissions: 0o644)
            try runHelper(.makeExecutable, script)
            #expect(mode(script) == Permissions.makingExecutable(0o644, umask: currentUmask()))
            #expect(!ExecutableAction(function: .makeExecutable).isAvailable(for: select(script)))
            #expect(ExecutableAction(function: .removeExecutable).isAvailable(for: select(script)))
            #expect(try runProcess(script.path(percentEncoded: false)).standardOutput == "ran\n")
            // Files that a sandboxed process changes get quarantine; the helper runs outside the sandbox.
            #expect(getxattr(script.path(percentEncoded: false), "com.apple.quarantine", nil, 0, 0, 0) < 0)
        }

        @Test("Changes through a symbolic link apply to the file, like chmod")
        func throughLink() throws {
            let script = try items.root.makeFile("script.sh", permissions: 0o755)
            let link = try items.root.makeLink("script link", to: "script.sh")
            try runHelper(.removeExecutable, link)
            #expect(mode(script) == 0o644)
        }

        @Test("Folders and several items at once")
        func foldersAndSeveralItems() throws {
            let folder = try items.root.makeFolder("Dir")
            let file = try items.root.makeFile("file.txt")
            try runHelper(.groupReadWrite, folder)
            #expect(mode(folder) == 0o775)
            try runHelper(.everyoneNoAccess, folder, file)
            #expect(mode(folder) == 0o770)
            #expect(mode(file) == 0o640)
            try runHelper(.ownerReadOnly, folder)
            #expect(mode(folder) == 0o570)
            try runHelper(.ownerReadWrite, folder)
            #expect(mode(folder) == 0o770)
        }

        @Test("System files can't be changed")
        func systemFile() {
            #expect(throws: (any Error).self) {
                try runHelper(.ownerReadOnly, URL(filePath: "/System/Library/CoreServices/SystemVersion.plist"))
            }
        }
    }
}
