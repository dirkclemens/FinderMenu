import AppKit
import SwiftUI

/// The destination folders of “Copy To” and “Move To”, below the checkbox of “Copy To”: one
/// row per folder with a button that removes it, and “Add Folder…” to choose more.
///
/// The app runs in the sandbox and may not look at the folders, so the icons only tell local
/// folders from folders on network shares.
struct DestinationFoldersEditor: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("These folders appear under “Copy To” and “Move To”.")
                .font(.callout)
                .foregroundStyle(.secondary)
            if store.settings.destinations.isEmpty {
                Text("No destination folders yet.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(store.settings.destinations, id: \.path) { destination in
                HStack(spacing: 8) {
                    Image(systemName: destination.isOnNetworkShare ? "externaldrive.connected.to.line.below" : "folder")
                        .foregroundStyle(.tint)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: destination.name)
                        Text(verbatim: Self.location(of: destination))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button {
                        remove(destination)
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                    .help(Text("Remove"))
                }
            }
            Button("Add Folder…", action: addFolders)
        }
    }

    private func remove(_ destination: DestinationFolder) {
        store.update { settings in
            let remaining = settings.destinations.filter { $0 != destination }
            settings.destinationFolders = remaining.isEmpty ? nil : remaining
        }
    }

    private func addFolders() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = true
        panel.message = String(localized: "Choose the folders that “Copy To” and “Move To” offer.", comment: "Message of the dialog that adds destination folders")
        panel.prompt = String(localized: "Add", comment: "Button of the dialog that adds destination folders")
        guard panel.runModal() == .OK else { return }
        let added = panel.urls.map(DestinationFolder.init(folder:))
        store.update { settings in
            var destinations = settings.destinations
            for destination in added where !destinations.contains(where: { $0.path == destination.path }) {
                destinations.append(destination)
            }
            settings.destinationFolders = destinations.isEmpty ? nil : destinations
        }
    }

    /// Where the folder is, e.g. `~/Projekte`, or `/Volumes/Austausch/Projekte on “nas.local”`.
    static func location(of destination: DestinationFolder) -> String {
        let path = HomeDirectory.abbreviate(destination.path)
        guard let server = destination.shareURL.flatMap(URL.init(string:))?.host() else { return path }
        return String(localized: "\(path) on “\(server)”", comment: "Location of a destination folder on a network share; the placeholders are a path and a server name")
    }
}
