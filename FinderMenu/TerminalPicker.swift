import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Chooses the app that "Open in Terminal" uses: one of the installed terminal apps that
/// FinderMenu knows, or any other app via "Other App…".
struct TerminalPicker: View {
    @Environment(SettingsStore.self) private var store
    @Environment(\.appearsActive) private var appearsActive
    @State private var apps: [TerminalApp] = []

    var body: some View {
        HStack {
            Picker("Open folders with:", selection: selectedBundleIdentifier) {
                ForEach(apps) { app in
                    Label {
                        Text(verbatim: app.name)
                    } icon: {
                        Image(nsImage: app.icon)
                    }
                    .tag(app.bundleIdentifier)
                }
            }
            .fixedSize()
            Button("Other App…", action: chooseOtherApp)
        }
        .onChange(of: appearsActive, initial: true) {
            // Terminal apps may have been installed or removed in the meantime.
            if appearsActive {
                reloadApps()
            }
        }
        .onChange(of: store.settings.terminalBundleIdentifier) {
            reloadApps()
        }
    }

    /// The app shown in the picker: the chosen one, or Terminal if none is chosen.
    private var selectedBundleIdentifier: Binding<String> {
        Binding {
            TerminalApp.preferred(in: store.settings)?.bundleIdentifier ?? TerminalApp.defaultBundleIdentifier
        } set: { bundleIdentifier in
            store.update { $0.terminalBundleIdentifier = bundleIdentifier }
        }
    }

    /// The installed known terminal apps, plus the chosen app if it isn't one of them.
    private func reloadApps() {
        var apps = TerminalApp.installed
        if let chosen = TerminalApp.preferred(in: store.settings), !apps.contains(chosen) {
            apps.append(chosen)
        }
        self.apps = apps
    }

    private func chooseOtherApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        panel.message = String(localized: "Choose the app that should open folders.")
        panel.prompt = String(localized: "Choose")
        guard panel.runModal() == .OK, let url = panel.url,
              let bundleIdentifier = Bundle(url: url)?.bundleIdentifier
        else { return }

        guard TerminalApp(bundleIdentifier: bundleIdentifier) != nil else {
            let name = FileManager.default.displayName(atPath: url.path(percentEncoded: false))
            store.report(String(localized: "macOS can’t find “\(name)”. Move the app to the Applications folder and try again."))
            return
        }
        store.update { $0.terminalBundleIdentifier = bundleIdentifier }
    }
}
