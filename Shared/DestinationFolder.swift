import Foundation

/// A folder that “Copy To” and “Move To” offer, chosen in the FinderMenu app.
nonisolated struct DestinationFolder: Codable, Hashable, Sendable {
    /// Where the folder is, e.g. `/Users/name/Projekte` or `/Volumes/Austausch/Projekte`.
    var path: String

    /// For folders on a network share: the share's address, e.g. `smb://nas.local/Austausch`, so
    /// that FinderMenuHelper can connect it again; `nil` for local folders.
    var shareURL: String?

    /// For folders on a network share: the path within the share, e.g. `Projekte`; empty for
    /// the share itself. Needed because a share can be mounted under another name, e.g.
    /// `/Volumes/Austausch-1`.
    var pathInShare: String?

    /// The folder's name, e.g. `Projekte`.
    var name: String {
        URL(filePath: path).lastPathComponent
    }

    /// `true` for folders on a network share.
    var isOnNetworkShare: Bool {
        shareURL != nil
    }
}

extension DestinationFolder {
    /// The destination for a folder that the user chose. For folders on network volumes, the
    /// share's address and the path within it are kept as well.
    nonisolated init(folder url: URL) {
        path = url.plainPath
        let values = try? url.resourceValues(forKeys: [.volumeIsLocalKey, .volumeURLForRemountingKey, .volumeURLKey])
        guard values?.volumeIsLocal == false, let share = values?.volumeURLForRemounting, let volume = values?.volume else { return }
        shareURL = share.absoluteString
        let volumePath = volume.plainPath
        pathInShare = path.hasPrefix(volumePath) ? String(path.dropFirst(volumePath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/")) : ""
    }
}
