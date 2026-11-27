import Foundation

/// Quoting for zsh and bash, shared by the copy functions of the extension and the scripts of
/// FinderMenuHelper.
nonisolated enum Shell {
    /// Quotes `argument` for zsh and bash, e.g. `'/Users/name/My Files'` or `'Rock'\''n'\''Roll'`.
    /// Arguments without special characters, such as `/Users/name/Documents`, stay unquoted.
    static func quote(_ argument: String) -> String {
        if !argument.isEmpty, argument.unicodeScalars.allSatisfy(unquotedCharacters.contains) {
            return argument
        }
        return "'" + argument.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }

    /// Characters that never have a special meaning in zsh or bash.
    private static let unquotedCharacters = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._-+,:@"
    )
}
