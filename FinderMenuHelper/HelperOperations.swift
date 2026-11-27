import Foundation

/// Runs a request in FinderMenuHelper: the part of a function that changes files.
///
/// To add a function that changes files, let its action in the extension conform to
/// `HelperAction` and run the change here, in a `case` for the function.
enum HelperOperations {
    /// Runs the request and returns the files and folders that Finder should select afterwards,
    /// e.g. new links; empty if there is nothing to show.
    ///
    /// `askName` asks for the name of a new file in a folder and gets a suggestion; it returns
    /// `nil` if the user cancels. FinderMenuHelper shows ``NameDialog``; by default the suggestion
    /// is taken.
    static func run(
        _ request: HelperRequest,
        askName: (_ function: MenuFunction, _ folder: URL, _ suggestion: String) -> String? = { _, _, suggestion in suggestion }
    ) throws -> [URL] {
        let items = request.paths.map { URL(filePath: $0) }
        switch request.function {
        case .openWindowSideBySide, .openWindowStacked:
            guard let folder = items.first else { throw HelperError.unsupported(request.function) }
            let arrangement: WindowArrangement = request.function == .openWindowStacked ? .stacked : .sideBySide
            // The helper runs its requests on the main thread.
            try MainActor.assumeIsolated {
                try FinderWindows.open(folder, arrangement: arrangement)
            }
        case .launchAsAdministrator:
            guard let item = items.first else { throw HelperError.unsupported(request.function) }
            try AdministratorLaunch.launch(item)
        case .newTextFile, .newMarkdownFile, .newShellScript, .newEmptyFile:
            guard let folder = items.first, let template = NewFiles.template(for: request.function) else {
                throw HelperError.unsupported(request.function)
            }
            let suggestion = NewFiles.suggestedName(for: template, in: folder)
            guard let name = askName(request.function, folder, suggestion) else { return [] }
            return [try NewFiles.create(named: name, from: template, in: folder)]
        case .makeSymbolicLink:
            return try SymbolicLinks.make(for: items)
        case .copyToFolder, .moveToFolder:
            guard let argument = request.argument,
                  let destination = try? JSONDecoder().decode(DestinationFolder.self, from: Data(argument.utf8))
            else { throw HelperError.unsupported(request.function) }
            do {
                // The helper runs its requests on the main thread.
                _ = try MainActor.assumeIsolated {
                    try BackgroundWork.run(title: String(localized: request.function.name)) { progress in
                        try FileTransfers.transfer(items, to: destination, moving: request.function == .moveToFolder, progress: progress)
                    }
                }
            } catch TransferError.cancelled {
                return []
            }
        case .makeExecutable:
            try PermissionChanges.makeExecutable(items)
        case .removeExecutable:
            try PermissionChanges.removeExecutable(items)
        case .ownerReadWrite, .ownerReadOnly, .ownerNoAccess, .groupReadWrite, .groupReadOnly,
             .groupNoAccess, .everyoneReadWrite, .everyoneReadOnly, .everyoneNoAccess:
            guard let change = request.function.permissionChange else { throw HelperError.unsupported(request.function) }
            try PermissionChanges.set(change.access, for: change.permissionClass, on: items)
        default:
            throw HelperError.unsupported(request.function)
        }
        return []
    }
}

/// Errors of FinderMenuHelper itself.
enum HelperError: LocalizedError {
    /// The extension asked for a function that the helper doesn't run, e.g. because they come
    /// from different versions of FinderMenu.
    case unsupported(MenuFunction)

    var errorDescription: String? {
        switch self {
        case .unsupported(let function):
            String(localized: "FinderMenuHelper can’t run “\(String(localized: function.name))”.", comment: "Error message; the placeholder is the name of a function")
        }
    }
}
