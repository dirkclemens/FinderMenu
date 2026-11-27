import Foundation
import UniformTypeIdentifiers

/// Copies Markdown links to the items, e.g. `[Report.pdf](file:///Users/name/Report.pdf)`,
/// one per line. Images are copied as embedded images instead: `![Photo.jpg](file:///…)`.
struct CopyMarkdownLinkAction: CopyAction {
    func title(for selection: FinderSelection) -> String {
        let count = selection.count
        if selection.allConform(to: .image) {
            return count == 1
                ? String(localized: "Copy Markdown Image", comment: "Context menu item, one image selected")
                : String(localized: "Copy \(count) Markdown Images", comment: "Context menu item, several images selected")
        }
        return count == 1
            ? String(localized: "Copy Markdown Link", comment: "Context menu item, one item selected")
            : String(localized: "Copy \(count) Markdown Links", comment: "Context menu item, several items selected")
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map(markdown(for:)).joined(separator: "\n")
    }

    private func markdown(for item: FinderItem) -> String {
        // Brackets would end the link text early, parentheses the link target.
        var text = ""
        for character in item.name {
            if "\\[]".contains(character) {
                text.append("\\")
            }
            text.append(character)
        }
        let target = URL(filePath: item.path, directoryHint: item.isFolder ? .isDirectory : .notDirectory)
            .absoluteString
            .replacingOccurrences(of: "(", with: "%28")
            .replacingOccurrences(of: ")", with: "%29")
        return (item.conforms(to: .image) ? "!" : "") + "[\(text)](\(target))"
    }
}
