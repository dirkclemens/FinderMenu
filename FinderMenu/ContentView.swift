import FinderSync
import SwiftUI

/// Shows whether the Finder extension is enabled and, while “New Window” is on, whether it may
/// arrange Finder windows, and lets the user choose which functions appear in the Finder
/// context menu.
struct ContentView: View {
    @Environment(\.appearsActive) private var appearsActive
    @Environment(SettingsStore.self) private var store
    @State private var isExtensionEnabled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            Divider()
            extensionStatus
            if store.settings.isVisible(.openWindowSideBySide) || store.settings.isVisible(.openWindowStacked) {
                Divider()
                FinderAccessView()
            }
            Divider()
            // The list is longer than most screens allow, so it scrolls; the window can be resized.
            ScrollView {
                FunctionSettingsView()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 240, idealHeight: 560)
        }
        .padding(24)
        .frame(width: 480)
        .onChange(of: appearsActive, initial: true) {
            // The extension is switched on in System Settings, and the settings file may have
            // changed in the meantime, so check both again on return.
            if appearsActive {
                isExtensionEnabled = FIFinderSyncController.isExtensionEnabled
                store.reload()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "contextualmenu.and.cursorarrow")
                .font(.system(size: 34))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("FinderMenu")
                    .font(.title2.bold())
                Text("Adds functions to the Finder context menu.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var extensionStatus: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isExtensionEnabled {
                Label {
                    Text("The Finder extension is enabled.")
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } else {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("The Finder extension is not enabled yet.")
                        Text("Turn on “FinderMenu” under Finder extensions in System Settings.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
            Button("Open Extension Settings…") {
                FIFinderSyncController.showExtensionManagementInterface()
            }
        }
    }
}

#Preview {
    ContentView()
        .environment(SettingsStore())
}
