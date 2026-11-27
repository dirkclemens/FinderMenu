extension MenuFunction {
    /// The action that implements the function in the Finder extension.
    var action: any FinderAction {
        switch self {
        case .openInTerminal: OpenInTerminalAction()
        case .openOnGitHub: OpenOnGitHubAction()
        case .openWindowSideBySide, .openWindowStacked: NewWindowAction(function: self)
        case .launchAsAdministrator: LaunchAsAdministratorAction()
        case .newTextFile, .newMarkdownFile, .newShellScript, .newEmptyFile: NewFileAction(function: self)
        case .makeSymbolicLink: MakeSymbolicLinkAction()
        case .copyToFolder, .moveToFolder: TransferAction(function: self)
        case .makeExecutable, .removeExecutable: ExecutableAction(function: self)
        case .ownerReadWrite, .ownerReadOnly, .ownerNoAccess, .groupReadWrite, .groupReadOnly,
             .groupNoAccess, .everyoneReadWrite, .everyoneReadOnly, .everyoneNoAccess:
            PermissionAction(function: self)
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
