import Foundation

/// Creates the files of the New File submenu.
enum NewFiles {
    /// What a new file of a kind looks like.
    struct Template: Equatable {
        /// `txt`, `md`, `sh`, or `nil` for a file without extension.
        let pathExtension: String?
        let contents: String
        /// Shell scripts are executable right away.
        let isExecutable: Bool
    }

    /// The template of a New File function; `nil` for other functions.
    static func template(for function: MenuFunction) -> Template? {
        switch function {
        case .newTextFile: Template(pathExtension: "txt", contents: "", isExecutable: false)
        case .newMarkdownFile: Template(pathExtension: "md", contents: "", isExecutable: false)
        case .newShellScript: Template(pathExtension: "sh", contents: "#!/bin/zsh\n\n", isExecutable: true)
        case .newEmptyFile: Template(pathExtension: nil, contents: "", isExecutable: false)
        default: nil
        }
    }

    /// The name that the dialog suggests, e.g. `Untitled.txt` (German: `Ohne Titel.txt`), with a
    /// number if the name is taken.
    static func suggestedName(for template: Template, in folder: URL) -> String {
        let name = String(localized: "Untitled", comment: "Suggested name of a new file, as in TextEdit")
        return FileNames.freeURL(in: folder, name: name, pathExtension: template.pathExtension).lastPathComponent
    }

    /// Creates the file `name` in `folder` and returns it. Fails if the name is taken or can't be
    /// a file name, instead of overwriting or creating subfolders.
    static func create(named name: String, from template: Template, in folder: URL) throws -> URL {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != ".", trimmed != "..", !trimmed.contains("/") else {
            throw NewFileError.invalidName(name)
        }
        let file = folder.appending(path: trimmed)
        try Data(template.contents.utf8).write(to: file, options: .withoutOverwriting)
        if template.isExecutable {
            try PermissionChanges.makeExecutable([file])
        }
        return file
    }
}

enum NewFileError: LocalizedError {
    case invalidName(String)

    var errorDescription: String? {
        switch self {
        case .invalidName(let name):
            String(localized: "“\(name)” can’t be used as a file name.", comment: "Error message; the placeholder is a name the user typed")
        }
    }
}
