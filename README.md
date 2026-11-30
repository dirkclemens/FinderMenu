# FinderMenu

More functions in the Finder's context menu: copy paths and names in many formats, open folders in Terminal, open a repository on GitHub, create new files, copy or move to your favourite folders, make symbolic links, change permissions and more. A Finder Sync extension adds the entries; the app shows whether the extension is enabled and lets you choose which functions appear.

## Features

**Copy**
- Path, path with `~`, path quoted for Terminal, file or folder name, name without extension
- `cd` command for a folder
- Markdown link, or Markdown image for pictures
- Several selected items: one per line (paths for Terminal: space-separated on one line)

**Open**
- Open in Terminal – in the terminal app of your choice
- Open on GitHub – the repository page of the selected file or folder
- New window side by side or one above the other, sharing the screen with the front Finder window
- Launch as Administrator – runs an app or executable with `sudo` in your terminal

**Create and organise**
- New file: text file, Markdown file, shell script (executable, starts with `#!/bin/zsh`), empty file
- Copy To / Move To – your own list of destination folders, network shares included; never overwrites, shows progress for longer transfers
- Make Symbolic Link

**Permissions**
- Make executable (`chmod +x`) or not executable (`chmod -x`)
- Owner, group and everyone else: read & write, read only, no access

**App**
- Shows whether the Finder extension is enabled and whether "New Window" may control the Finder
- Turn each function on or off, choose the terminal app, edit the destination folders
- English and German

## Requirements

- macOS 14 Sonoma or later
- Apple Silicon or Intel (universal build)
- Turn on "FinderMenu" under Finder extensions in System Settings (the app shows the status and opens the right place)

## Download

A ready-to-run build is available on the [Releases](https://github.com/dirkclemens/FinderMenu/releases/latest) page as `FinderMenu.dmg` (ad-hoc signed, universal: Apple Silicon and Intel). Since it isn't notarized by Apple, macOS blocks it on first launch. Remove the quarantine flag before opening:

```bash
xattr -dr com.apple.quarantine /Applications/FinderMenu.app
```

Alternatively, right-click the app in Finder and choose "Open". Open the app once after installing so macOS registers its Finder extension.

## Build from source

Open `FinderMenu.xcodeproj` in Xcode and run the `FinderMenu` scheme. The project has three targets: the app, the Finder Sync extension (`FinderMenuExtension`) and a helper (`FinderMenuHelper`) that performs the file changes outside the extension's sandbox. How to add your own functions is described (in German) in [Docs/Funktionen-hinzufuegen.md](Docs/Funktionen-hinzufuegen.md).

The shared About window comes from the Swift package [AboutKit](https://github.com/dirkclemens/AboutKit), which Xcode resolves automatically.

## License

This project is licensed under the [PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0) — see [LICENSE](LICENSE) for details. Free for noncommercial use; commercial use requires a separate license from the author.
