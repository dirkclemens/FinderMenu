import Foundation

/// Runs a request in FinderMenuHelper: the part of a function that changes files.
///
/// To add a function that changes files, let its action in the extension conform to
/// `HelperAction` and run the change here, in a `case` for the function.
enum HelperOperations {
    /// Runs the request and returns the files and folders that Finder should select afterwards,
    /// e.g. new links; empty if there is nothing to show.
    static func run(_ request: HelperRequest) throws -> [URL] {
        let items = request.paths.map { URL(filePath: $0) }
        switch request.function {
        case .makeSymbolicLink:
            return try SymbolicLinks.make(for: items)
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
