import SwiftUI

/// The context menu's functions in menu order, each with a checkbox that shows or hides it in
/// Finder. The list follows ``MenuLayout``, so new functions appear here automatically.
struct FunctionSettingsView: View {
    @Environment(SettingsStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Show in the Finder context menu:")
                .font(.headline)
            EntryList(entries: MenuLayout.entries)
            if let errorMessage = store.errorMessage {
                Text(errorMessage)
                    .font(.callout)
                    .foregroundStyle(.red)
            }
            Text("With several items selected, each one is copied on its own line, for Terminal separated by spaces.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

/// The entries of one menu level; a submenu's entries are indented below its title.
private struct EntryList: View {
    let entries: [MenuEntry]

    var body: some View {
        ForEach(entries.indices, id: \.self) { index in
            switch entries[index] {
            case .function(let function):
                FunctionToggle(function: function)
            case .submenu(let title, let symbolName, let entries):
                Label {
                    HStack(spacing: 4) {
                        Text(title)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: symbolName)
                        .foregroundStyle(.tint)
                }
                .padding(.leading, 22)  // Lines up with the labels of the checkboxes.
                VStack(alignment: .leading, spacing: 12) {
                    EntryList(entries: entries)
                }
                .padding(.leading, 28)
            case .separator:
                EmptyView()
            }
        }
    }
}

/// A function with its symbol, name and an example, and a checkbox that shows or hides it.
private struct FunctionToggle: View {
    let function: MenuFunction
    @Environment(SettingsStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: isVisible) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(function.name)
                        if let example = function.example {
                            // Verbatim, so that examples such as Markdown links aren't rendered as Markdown.
                            Text(verbatim: String(localized: example))
                                .font(.callout.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: function.symbolName)
                        .foregroundStyle(.tint)
                }
            }
            .toggleStyle(.checkbox)

            if function == .openInTerminal {
                TerminalPicker()
                    .padding(.leading, 50)
                    .disabled(!store.settings.isVisible(function))
            }
        }
    }

    private var isVisible: Binding<Bool> {
        Binding {
            store.settings.isVisible(function)
        } set: { isVisible in
            store.update { $0.setVisible(isVisible, for: function) }
        }
    }
}

#Preview {
    FunctionSettingsView()
        .environment(SettingsStore())
        .padding()
}
