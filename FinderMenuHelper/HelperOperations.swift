import Foundation

/// Runs a request in FinderMenuHelper: the part of a function that changes files.
///
/// To add a function that changes files, let its action in the extension conform to
/// `HelperAction` and run the change here, in a `case` for the function.
enum HelperOperations {
    static func run(_ request: HelperRequest) throws {
        switch request.function {
        default:
            throw HelperError.unsupported(request.function)
        }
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
