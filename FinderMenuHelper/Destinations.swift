import Foundation
import NetFS

/// Finds a destination folder of “Copy To” and “Move To” and connects its network share if
/// needed.
enum Destinations {
    /// A mounted volume with the address of its share, if it is one.
    typealias Volume = (root: URL, shareURL: URL?)

    /// Where `destination` is now. A folder on a network share whose share isn't connected is
    /// connected first with `connect`, which returns the mount point; the share may then be
    /// mounted under another name than before.
    static func resolve(
        _ destination: DestinationFolder,
        mountedVolumes: () -> [Volume] = mountedVolumes,
        connect: (URL) throws -> URL = connect
    ) throws -> URL {
        let folder = URL(filePath: destination.path, directoryHint: .isDirectory)
        if isFolder(folder) {
            return folder
        }
        guard let share = destination.shareURL.flatMap(URL.init(string:)) else {
            throw TransferError.destinationMissing(destination.name)
        }
        let pathInShare = destination.pathInShare ?? ""
        let root = try mountedVolumes().first { $0.shareURL.map { isSameShare($0, share) } ?? false }?.root ?? connect(share)
        let folderInShare = pathInShare.isEmpty ? root : root.appending(path: pathInShare, directoryHint: .isDirectory)
        guard isFolder(folderInShare) else { throw TransferError.destinationMissing(destination.name) }
        return folderInShare
    }

    /// The mounted volumes and, for network volumes, the addresses of their shares.
    static func mountedVolumes() -> [Volume] {
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeURLForRemountingKey], options: [.skipHiddenVolumes]) ?? []
        return volumes.map { ($0, try? $0.resourceValues(forKeys: [.volumeURLForRemountingKey]).volumeURLForRemounting) }
    }

    /// Connects the network share at `url` like “Connect to Server” in Finder: with the password
    /// from the keychain or, if needed, a dialog that asks for it. Returns the mount point.
    static func connect(_ url: URL) throws -> URL {
        let openOptions = NSMutableDictionary()
        openOptions[kNAUIOptionKey] = kNAUIOptionAllowUI
        var mountPoints: Unmanaged<CFArray>?
        let status = NetFSMountURLSync(url as CFURL, nil, nil, nil, openOptions, nil, &mountPoints)
        if status == ECANCELED || status == Int32(userCanceledErr) {
            throw TransferError.cancelled
        }
        guard status == 0, let path = (mountPoints?.takeRetainedValue() as? [String])?.first else {
            // Connected in the meantime, e.g. by Finder.
            if status == EEXIST, let root = mountedVolumes().first(where: { $0.shareURL.map { isSameShare($0, url) } ?? false })?.root {
                return root
            }
            throw TransferError.connectionFailed(url.host() ?? url.absoluteString, Int(status))
        }
        return URL(filePath: path, directoryHint: .isDirectory)
    }

    /// Whether two addresses name the same share; user names and case don't matter.
    static func isSameShare(_ first: URL, _ second: URL) -> Bool {
        func key(_ url: URL) -> String {
            let path = url.path(percentEncoded: false)
            return [url.scheme ?? "", url.host() ?? "", path.hasSuffix("/") ? String(path.dropLast()) : path].joined(separator: "|").lowercased()
        }
        return key(first) == key(second)
    }

    private static func isFolder(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory) && isDirectory.boolValue
    }
}

/// Errors of “Copy To” and “Move To”.
enum TransferError: LocalizedError, Equatable {
    case intoItself(String)
    case movedIntoItself(String)
    case destinationMissing(String)
    case connectionFailed(String, Int)
    /// The user cancelled, e.g. the password dialog of a network share; no message needed.
    case cancelled

    var errorDescription: String? {
        switch self {
        case .intoItself(let name):
            String(localized: "“\(name)” can’t be copied into itself.", comment: "Error message; the placeholder is the name of a folder")
        case .movedIntoItself(let name):
            String(localized: "“\(name)” can’t be moved into itself.", comment: "Error message; the placeholder is the name of a folder")
        case .destinationMissing(let name):
            String(localized: "The folder “\(name)” doesn’t exist. Choose it again in FinderMenu.", comment: "Error message; the placeholder is the name of a destination folder")
        case .connectionFailed(let server, let code):
            String(localized: "FinderMenu couldn’t connect to “\(server)” (error \(code)).", comment: "Error message; the placeholders are a server name and an error number")
        case .cancelled:
            String(localized: "Cancelled.", comment: "Error message when the user cancelled")
        }
    }
}
