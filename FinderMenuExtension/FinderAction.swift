import AppKit

/// What a context menu function does: when it is offered, how its menu item is titled and what
/// happens when it is chosen.
///
/// To add a function, add a case to ``MenuFunction``, create a type that conforms to
/// `FinderAction` (or to ``CopyAction`` for functions that copy text), map the case to it in
/// `MenuFunction+Action.swift` and place the case in ``MenuLayout/entries``. Implement
/// ``isAvailable(for:)`` to offer a function only for certain file types or only for folders:
///
/// ```swift
/// func isAvailable(for selection: FinderSelection) -> Bool {
///     selection.allConform(to: .image)
/// }
/// ```
///
/// `Docs/Funktionen-hinzufuegen.md` describes all steps in detail.
protocol FinderAction: Sendable {
    /// Whether the menu offers this action for the selection. By default it always does.
    ///
    /// Called for every right-click, so it must be fast: it must not read the contents of the
    /// selected files, but may read small files such as the settings or a Git configuration.
    func isAvailable(for selection: FinderSelection) -> Bool

    /// The menu item's title, which may depend on the selection (e.g. singular or plural).
    func title(for selection: FinderSelection) -> String

    /// An image that replaces the function's SF Symbol, such as an app icon. By default there
    /// is none.
    func image(for selection: FinderSelection) -> NSImage?

    /// Runs the action for the selected items.
    func perform(on selection: FinderSelection)
}

extension FinderAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        true
    }

    func image(for selection: FinderSelection) -> NSImage? {
        nil
    }
}

/// A function that copies text about the selection to the clipboard, such as paths or names.
///
/// Copy functions only describe the text; ``perform(on:)`` puts it on the clipboard.
protocol CopyAction: FinderAction {
    /// The text to copy. By convention, each item goes on its own line.
    func text(for selection: FinderSelection) -> String
}

extension CopyAction {
    func perform(on selection: FinderSelection) {
        Clipboard.copy(text(for: selection))
    }
}
