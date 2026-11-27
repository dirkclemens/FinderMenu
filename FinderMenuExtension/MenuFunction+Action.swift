extension MenuFunction {
    /// The action that implements the function in the Finder extension.
    var action: any FinderAction {
        switch self {
        case .openInTerminal: OpenInTerminalAction()
        case .openOnGitHub: OpenOnGitHubAction()
        case .makeSymbolicLink: MakeSymbolicLinkAction()
        case .copyPath: CopyPathAction()
        case .copyName: CopyNameAction()
        case .copyNameWithoutExtension: CopyNameWithoutExtensionAction()
        case .copyHomeRelativePath: CopyHomeRelativePathAction()
        case .copyTerminalPath: CopyTerminalPathAction()
        case .copyChangeDirectoryCommand: CopyChangeDirectoryCommandAction()
        case .copyMarkdownLink: CopyMarkdownLinkAction()
        }
    }
}
