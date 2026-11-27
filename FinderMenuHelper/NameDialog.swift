import AppKit

/// Asks for the name of a new file.
enum NameDialog {
    /// Shows a dialog titled `title` with a text field that contains `suggestion`, its name
    /// selected without the extension, as when renaming in Finder. Returns the entered name, or
    /// `nil` if the user cancels.
    @MainActor static func ask(title: String, folder: URL, suggestion: String) -> String? {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.activate()

        let (alert, field) = makeAlert(title: title, folder: folder, suggestion: suggestion)
        // Runs once the dialog shows and the field is being edited.
        DispatchQueue.main.async {
            let baseName = (suggestion as NSString).deletingPathExtension as NSString
            field.currentEditor()?.selectedRange = NSRange(location: 0, length: baseName.length)
        }
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        return field.stringValue
    }

    /// The dialog and its text field, not shown yet.
    @MainActor static func makeAlert(title: String, folder: URL, suggestion: String) -> (NSAlert, NSTextField) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = String(localized: "The file will be created in “\(folder.lastPathComponent)”.", comment: "Message of the dialog that asks for the name of a new file; the placeholder is a folder name")
        alert.icon = MainApplication.icon
        alert.addButton(withTitle: String(localized: "Create", comment: "Button that creates the new file"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Button that closes the dialog without creating a file"))

        let field = NSTextField(string: suggestion)
        field.frame = NSRect(x: 0, y: 0, width: 300, height: 24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        return (alert, field)
    }
}
