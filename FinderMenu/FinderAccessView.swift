import AppKit
import Observation
import SwiftUI
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "FinderAccess")

/// Shows whether “New Window” may arrange Finder windows and lets the user give the permission
/// before the first new window, or find the switch in System Settings.
struct FinderAccessView: View {
    @Environment(\.appearsActive) private var appearsActive
    @State private var access = FinderAccessModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch access.status {
            case .allowed:
                Label {
                    Text("FinderMenu may arrange Finder windows.")
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            case .denied:
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("FinderMenu isn’t allowed to arrange Finder windows.")
                        Text("“New Window” then opens folders without arranging the windows. Turn on “Finder” below “FinderMenu” under Privacy & Security > Automation.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                Button("Open Automation Settings…") {
                    NSWorkspace.shared.open(FinderAccessModel.automationSettingsURL)
                }
            case .notAsked, .unknown, nil:
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("“New Window” needs permission to control Finder.")
                        Text("macOS asks for it the first time. If you allow it now, FinderMenu also appears under Privacy & Security > Automation.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "questionmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                Button("Ask for Permission…") {
                    Task { await access.check(askingUser: true) }
                }
                .disabled(access.isChecking)
            }
        }
        .onChange(of: appearsActive, initial: true) {
            // The permission can be changed in System Settings in the meantime.
            if appearsActive {
                Task { await access.check(askingUser: false) }
            }
        }
    }
}

/// FinderMenuHelper's permission to control Finder, as the app shows it. Only the helper can
/// check it (see ``FinderAccessExchange``), so every check starts the helper and waits until it
/// quits.
@Observable final class FinderAccessModel {
    /// System Settings > Privacy & Security > Automation
    static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!

    /// The last known status; `nil` until the helper has checked it once.
    private(set) var status: FinderAccessStatus?

    /// Whether a check is running. Asking runs as long as the user takes to answer.
    private(set) var isChecking = false

    private let exchange: FinderAccessExchange

    init(exchange: FinderAccessExchange = .shared) {
        self.exchange = exchange
        status = exchange.loadResult()?.status
    }

    /// Lets the helper check the permission and, with `askingUser`, lets macOS ask the user if it
    /// hasn't yet. Does nothing while another check runs.
    func check(askingUser: Bool) async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        do {
            try exchange.add(FinderAccessExchange.Request(asksUser: askingUser))
            let configuration = NSWorkspace.OpenConfiguration()
            // A new instance, because a helper that is still busy, e.g. copying, wouldn't see the request.
            configuration.createsNewApplicationInstance = true
            configuration.activates = false
            configuration.addsToRecentItems = false
            let helper = try await NSWorkspace.shared.openApplication(at: Self.helperURL, configuration: configuration)
            while !helper.isTerminated {
                try await Task.sleep(for: .milliseconds(200))
            }
        } catch {
            logger.error("Could not check the permission to control Finder: \(error.localizedDescription, privacy: .public)")
        }
        if let result = exchange.loadResult() {
            status = result.status
        }
    }

    /// `FinderMenu.app/Contents/Helpers/FinderMenuHelper.app`
    static var helperURL: URL {
        Bundle.main.bundleURL.appending(path: "Contents/Helpers/FinderMenuHelper.app", directoryHint: .isDirectory)
    }
}

#Preview {
    FinderAccessView()
        .padding()
}
