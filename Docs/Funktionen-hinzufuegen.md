# FinderMenu um Funktionen erweitern

Diese Anleitung erklärt, wie die Finder-Erweiterung von FinderMenu aufgebaut ist und wie du neue Funktionen für das Kontextmenü hinzufügst: vom ersten Codegerüst über Bedingungen für Dateitypen und Ordner bis zu Untermenüs, Ein- und Ausschalten in der App, Sandbox-Grenzen, Übersetzung und Test.

## Inhalt

1. [Überblick](#1-überblick)
2. [Schnellstart: eine neue Funktion in sechs Schritten](#2-schnellstart-eine-neue-funktion-in-sechs-schritten)
3. [`MenuFunction`, `FinderAction` und `CopyAction`](#3-menufunction-finderaction-und-copyaction)
4. [Die Auswahl: `FinderSelection` und `FinderItem`](#4-die-auswahl-finderselection-und-finderitem)
5. [Funktionen abhängig von Dateityp, Ordner oder Ort](#5-funktionen-abhängig-von-dateityp-ordner-oder-ort)
6. [Funktionen in Untermenüs zusammenfassen](#6-funktionen-in-untermenüs-zusammenfassen)
7. [Funktionen ein- und ausschalten](#7-funktionen-ein--und-ausschalten)
8. [Was in der Sandbox möglich ist](#8-was-in-der-sandbox-möglich-ist)
9. [Übersetzung](#9-übersetzung)
10. [Testen und Fehlersuche](#10-testen-und-fehlersuche)
11. [Checkliste für neue Funktionen](#11-checkliste-für-neue-funktionen)
12. [Die vorhandenen Funktionen](#12-die-vorhandenen-funktionen)

---

## 1. Überblick

FinderMenu besteht aus drei Targets, gemeinsamem Code und Tests:

- **FinderMenu** ist die App. Sie zeigt an, ob die Erweiterung eingeschaltet ist und ob „Neues Fenster“ den Finder steuern darf, und enthält die Einstellungen: welche Funktionen im Kontextmenü erscheinen und welche Terminal-App Ordner öffnet. Für das Kontextmenü muss sie nicht laufen.
- **FinderMenuExtension** ist eine *Finder-Sync-Erweiterung*. Sie liefert die Menüeinträge und führt sie aus. Sie läuft als eigener Prozess im Hintergrund, nicht im Finder selbst. Stürzt sie ab, bleibt der Finder davon unberührt.
- **FinderMenuHelper** ist ein Hilfsprogramm ohne Dock-Symbol in `FinderMenu.app/Contents/Helpers`. Es führt die Funktionen aus, die Dateien ändern, denn in der Sandbox der Erweiterung geht das nicht sinnvoll (siehe [Abschnitt 8](#dateien-ändern-nur-über-findermenuhelper)). Die Erweiterung startet es für jeden Auftrag; danach beendet es sich wieder.
- **`Shared/`** gehört zu allen drei Targets und zu den Tests. Dort steht, welche Funktionen es gibt, wie das Menü aufgebaut ist und wie Aufträge an FinderMenuHelper aussehen. So verwenden alle dieselbe Liste.
- **FinderMenuTests** enthält die automatischen Tests. Es kompiliert den Code aus `Shared/`, `FinderMenuExtension/` und `FinderMenuHelper/` selbst mit und läuft ohne App und ohne Sandbox (siehe [Abschnitt 10.1](#101-automatische-tests)).

### Systemvoraussetzungen

FinderMenu läuft ab **macOS 14 Sonoma**, auf Macs mit Apple Silicon und mit Intel-Prozessor. Festgelegt ist das in den Build-Einstellungen des Projekts, nicht der einzelnen Targets, und gilt damit für App, Erweiterung, Helper und Tests:

| Einstellung | Wert | Wirkung |
|---|---|---|
| `MACOSX_DEPLOYMENT_TARGET` | `14.0` | Mindestversion; landet als `LSMinimumSystemVersion` in den Info.plists |
| `ARCHS` | `arm64 x86_64` | Universal Binary. Xcode 27 baut ohne diese Einstellung nur `arm64` (`ARCHS_STANDARD`). Debug-Builds enthalten trotzdem nur die Architektur des eigenen Macs (`ONLY_ACTIVE_ARCH`), Release-Builds beide. |

macOS 14 ist die Grenze, weil die App `@Observable`, `onChange(of:initial:)` und `NSApplication.activate()` verwendet und „In Terminal öffnen“ das Symbol `apple.terminal`; all das gibt es erst ab macOS 14. Für neue Funktionen heißt das:

- **Neuere APIs:** Der Compiler meldet einen Fehler, wenn Code eine API verwendet, die es unter macOS 14 noch nicht gibt. Dann die API mit `if #available(macOS 15, *)` absichern und für ältere Versionen einen Ersatz vorsehen.
- **SF Symbols** prüft der Compiler nicht. Fehlt ein Symbol auf einer älteren macOS-Version, bleibt der Platz im Menü leer. In der App SF Symbols steht im Informationsbereich, ab welcher Version es ein Symbol gibt.
- **Prüfen:** `lipo -archs FinderMenu.app/Contents/MacOS/FinderMenu` zeigt die Architekturen (`x86_64 arm64`), `vtool -show-build` die Mindestversion (`minos 14.0`); beides gilt auch für `PlugIns/FinderMenuExtension.appex` und `Helpers/FinderMenuHelper.app`.
- **Systemeinstellungen:** Der Schalter für die Erweiterung liegt unter macOS 14 bei Datenschutz & Sicherheit > Erweiterungen > Hinzugefügte Erweiterungen, ab macOS 15.2 bei Allgemein > Anmeldeobjekte & Erweiterungen. „Erweiterungseinstellungen öffnen …“ in der App öffnet jeweils die richtige Stelle. Die Automation-Erlaubnis liegt überall unter Datenschutz & Sicherheit > Automation.
- **Icon:** Xcode erzeugt aus `AppIcon.icon` zusätzlich fertige Bilder bis 1024 Pixel und `AppIcon.icns`, die ältere macOS-Versionen anzeigen.

### Die Bausteine einer Funktion

Jede Funktion besteht aus vier Teilen:

| Wo | Was |
|---|---|
| `Shared/MenuFunction.swift` | Ein Fall von `MenuFunction`: die Kennung der Funktion sowie Name, Symbol und Beispiel für die Einstellungen |
| `FinderMenuExtension/Actions/…Action.swift` | Das Verhalten: wann die Funktion angeboten wird, wie der Menüeintrag heißt und was beim Auswählen passiert |
| `FinderMenuExtension/MenuFunction+Action.swift` | Die Zuordnung, welcher Fall von welcher Aktion ausgeführt wird |
| `Shared/MenuLayout.swift` | Der Platz der Funktion im Menü und in der Liste der App |

Die App braucht für neue Funktionen keine Änderung: Ihre Liste mit den Kästchen zum Ein- und Ausschalten entsteht aus `MenuLayout` und `MenuFunction`.

### Was bei einem Rechtsklick passiert

1. Beim Start teilt `FinderSyncExtension` dem Finder mit, welche Ordner sie beobachtet: `/` und alle eingehängten Volumes. Beim Einhängen und Auswerfen von Volumes wird die Liste aktualisiert. Nur in beobachteten Ordnern fragt der Finder nach Menüeinträgen.
2. Bei einem Rechtsklick ruft der Finder `menu(for:)` auf und gibt an, wohin geklickt wurde (`FIMenuKind`).
3. `FinderSelection.current(for:)` ermittelt die betroffenen Dateien und Ordner (siehe [Abschnitt 4](#4-die-auswahl-finderselection-und-finderitem)), und die Erweiterung liest die Einstellungen.
4. `MenuBuilder` geht `MenuLayout.entries` durch. Funktionen, die in der App ausgeschaltet sind, fallen weg. Für alle anderen holt er die Aktion (`function.action`). Sie entscheidet mit `isAvailable(for:)`, ob sie für diese Auswahl angeboten wird, und liefert mit `title(for:)` ihren Menütext. Leere Untermenüs und überflüssige Trennlinien fallen weg.
5. Der Finder zeigt eine **Kopie** dieses Menüs an.
6. Wählst du einen Eintrag, ruft der Finder `runAction(_:)` der Erweiterung auf. Am Tag des Eintrags erkennt die Erweiterung die Funktion. Sie ermittelt die Auswahl erneut und ruft `perform(on:)` der zugehörigen Aktion auf. Ändert die Funktion Dateien, legt `perform(on:)` dafür einen Auftrag ab und startet FinderMenuHelper, der ihn ausführt.

> **Warum Tags?** In der Kopie, die der Finder anzeigt, bleiben nur einfache Eigenschaften der Menüeinträge erhalten: Titel, Symbol, Tag, Aktion und Untermenüs. `representedObject` und `target` gehen verloren. `MenuItemTag` speichert deshalb im Tag, welche Funktion gemeint ist, welche ihrer Varianten (siehe [Abschnitt 3](#mehrere-menüeinträge-varianten)) und in welcher Art von Menü sie gewählt wurde: `((Position in MenuFunction.allCases + 1) × 1000 + Variante + 1) × 10 + FIMenuKind`, mit 0 statt `Variante + 1` bei Funktionen ohne Varianten. Die Tags werden bei jedem Rechtsklick neu berechnet. Du kannst Funktionen also beliebig umsortieren und gruppieren und musst für neue Funktionen weder `MenuBuilder` noch `FinderSyncExtension` anfassen.

### Dateien

Gemeinsamer Code in `Shared/` (gehört zu allen drei Targets):

| Datei | Aufgabe |
|---|---|
| `MenuFunction.swift` | Alle Funktionen mit Kennung, Name, Symbol und Beispiel |
| **`MenuLayout.swift`** | **Reihenfolge und Untermenüs. Hier bekommt jede neue Funktion ihren Platz.** |
| `MenuEntry.swift` | Bausteine des Menüs: Funktion, Untermenü, Trennlinie |
| `SharedSettings.swift` | Einstellungen, die die App schreibt und die Erweiterung liest |
| `TerminalApp.swift` | Bekannte Terminal-Apps, ihr Name und Symbol und die eingestellte App |
| `DestinationFolder.swift` | Ein Zielordner von „Kopieren nach“ und „Bewegen nach“; bei Netzwerkfreigaben mit Adresse der Freigabe |
| `Permissions.swift` | Berechnet die POSIX-Rechte für das Untermenü „Berechtigungen“: wer (`PermissionClass`), was (`AccessLevel`) |
| `HelperRequest.swift` | Ein Auftrag an FinderMenuHelper (`HelperRequest`) und die Warteschlange, über die die Erweiterung ihn übergibt (`HelperRequestQueue`) |
| `FinderAccess.swift` | Ob FinderMenuHelper den Finder steuern darf (`FinderAccessStatus`), und die zwei Dateien, über die die App den Helper danach fragt (`FinderAccessExchange`) |
| `Shell.swift` | Setzt Pfade für zsh und bash in Anführungszeichen; Kopierfunktionen und die Skripte des Helpers nutzen es |
| `URL+PlainPath.swift` | `plainPath`: der Pfad ohne `/` am Ende, auch bei Ordnern |
| `HomeDirectory.swift` | Der echte Benutzerordner (siehe [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)) und die Abkürzung mit `~` |
| `Shared.xcstrings` | Namen und Beispiele der Funktionen und Titel der Untermenüs, Englisch und Deutsch |

Die Erweiterung in `FinderMenuExtension/`:

| Datei | Aufgabe |
|---|---|
| `FinderSyncExtension.swift` | Einstiegspunkt: beobachtet die Ordner, liefert das Menü und führt die gewählte Funktion aus |
| `MenuFunction+Action.swift` | Ordnet jeder Funktion ihre Aktion zu |
| `MenuBuilder.swift` | Baut aus dem Layout das Menü für die aktuelle Auswahl; enthält `MenuItemTag` |
| `FinderAction.swift` | Die Protokolle `FinderAction` und `CopyAction` sowie `ActionVariant` für Funktionen mit mehreren Menüeinträgen |
| `HelperClient.swift` | Das Protokoll `HelperAction` für Funktionen, die Dateien ändern, und das Starten von FinderMenuHelper |
| `FinderSelection.swift` | Die Auswahl (`FinderSelection`) und ein einzelnes Objekt daraus (`FinderItem`) |
| `Clipboard.swift` | Schreibt Text in die Zwischenablage |
| `GitHubRepository.swift` | Findet zu einem Objekt die Git-Arbeitskopie und ihr Repository auf github.com |
| `Actions/` | Eine Datei pro Aktion |
| `Localizable.xcstrings` | Menütitel auf Englisch und Deutsch |
| `Info.plist` | Meldet das Target als Finder-Sync-Erweiterung an |
| `FinderMenuExtension.entitlements` | Zusätzliche Sandbox-Rechte der Erweiterung (siehe [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)) |

Die App in `FinderMenu/`:

| Datei | Aufgabe |
|---|---|
| `ContentView.swift` | Fenster der App: Status der Erweiterung und Liste der Funktionen |
| `FinderAccessView.swift` | Ob „Neues Fenster“ den Finder steuern darf, mit „Erlaubnis anfragen …“ bzw. „Automation-Einstellungen öffnen …“; `FinderAccessModel` startet dafür FinderMenuHelper |
| `FunctionSettingsView.swift` | Liste der Funktionen mit Kästchen, aufgebaut aus `MenuLayout` |
| `TerminalPicker.swift` | Auswahl der Terminal-App unter „In Terminal öffnen“ |
| `DestinationFoldersEditor.swift` | Liste der Zielordner unter „Kopieren nach“; sie gilt auch für „Bewegen nach“ |
| `SettingsStore.swift` | Hält die Einstellungen für die Oberfläche und speichert jede Änderung sofort |
| `Localizable.xcstrings` | Texte der App |
| `InfoPlist.xcstrings` | Deutsche Fassung der Begründung, mit der macOS fragt, ob FinderMenu den Finder steuern darf |
| `FinderMenu.entitlements` | Schreibrecht für den Einstellungsordner |

Das Hilfsprogramm in `FinderMenuHelper/`:

| Datei | Aufgabe |
|---|---|
| `FinderMenuHelper.swift` | Einstiegspunkt: beantwortet die Frage der App nach der Finder-Erlaubnis, arbeitet die wartenden Aufträge ab und beendet sich |
| `HelperOperations.swift` | Führt einen Auftrag aus: der Teil einer Funktion, der Dateien ändert |
| `SymbolicLinks.swift` | Legt die Links von „Symbolischen Link erstellen“ an |
| `PermissionChanges.swift` | Ändert die Rechte für das Untermenü „Berechtigungen“ |
| `NewFiles.swift` | Vorlagen und Anlegen der Dateien von „Neue Datei“ |
| `FinderWindows.swift` | Ordnet für „Neues Fenster“ zwei Finder-Fenster per AppleScript an; `WindowLayout` rechnet aus, wo das neue Fenster in der Größe des aktuellen hinkommt |
| `FinderPermission.swift` | Prüft für die App, ob der Helper den Finder steuern darf, und lässt macOS auf Wunsch schon vorab fragen |
| `FileTransfers.swift` | Kopiert und bewegt für „Kopieren nach“ und „Bewegen nach“, ohne zu überschreiben |
| `Destinations.swift` | Findet einen Zielordner und verbindet seine Netzwerkfreigabe, falls nötig |
| `BackgroundWork.swift` | Führt längere Arbeit im Hintergrund aus und zeigt dabei ein Fortschrittsfenster mit „Abbrechen“ |
| `AdministratorLaunch.swift` | Schreibt das Skript für „Als Administrator starten“ und öffnet es im Terminal |
| `NameDialog.swift` | Fragt nach dem Namen einer neuen Datei |
| `FileNames.swift` | Freie Namen für neue Dateien, nummeriert wie im Finder |
| `ErrorAlert.swift` | Meldet einen Fehler in einem Dialog; `MainApplication.icon` liefert das App-Symbol für die Dialoge |
| `Localizable.xcstrings` | Texte des Hilfsprogramms auf Englisch und Deutsch |
| `InfoPlist.xcstrings` | Dieselbe Begründung für den Helper; maßgeblich ist die der App (siehe [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)) |

Die Tests in `FinderMenuTests/` (siehe [Abschnitt 10.1](#101-automatische-tests)):

| Datei | Aufgabe |
|---|---|
| `Support/TemporaryFolder.swift` | Ein temporärer Ordner pro Test; er wird danach gelöscht |
| `Support/SampleItems.swift` | Beispieldateien wie `Bericht.pdf`, `Ordner mit Leerzeichen/` und `Test.app/`, dazu `select(_:)` für eine Auswahl |
| `Support/Menus.swift` | `buildMenu(for:)` baut das Menü wie die Erweiterung, `describe(_:)` schreibt es als Text |
| `Support/Processes.swift` | Startet Programme wie zsh, git und osacompile |
| `…Tests.swift` | Eine Datei pro Thema, etwa `MenuTests.swift`, `CopyActionTests.swift` oder `TransferTests.swift` |

### Das Menü im Finder

Bei einer Datei im Benutzerordner sieht das Menü so aus:

```text
Symbolischen Link erstellen
Kopieren nach ▸
    Projekte
    Kunden
    ───────────────────────────────
    Ziele bearbeiten …
Bewegen nach ▸
Berechtigungen ▸
    Ausführbar machen (chmod +x)
    ───────────────────────────────
    Eigentümer ▸
        ◉ Lesen & Schreiben
        ○ Nur Lesen
        ○ Keine Rechte
    Gruppe ▸
    Alle anderen ▸
───────────────────────────────
Pfad kopieren
Dateinamen kopieren
Weitere Kopieroptionen ▸
    Dateinamen ohne Suffix kopieren
    ───────────────────────────────
    Pfad mit ~ kopieren
    Pfad für Terminal kopieren
    ───────────────────────────────
    Markdown-Link kopieren
```

Bei einem Ordner im Benutzerordner kommt „In Terminal öffnen“ hinzu, „Dateinamen ohne Suffix kopieren“ fällt weg, und im Untermenü erscheint der cd-Befehl:

```text
In Terminal öffnen
Neues Fenster ▸
    Nebeneinander
    Übereinander
───────────────────────────────
Neue Datei ▸
    Textdatei …
    Markdown-Datei …
    Shell-Skript …
    Leere Datei …
Symbolischen Link erstellen
Kopieren nach ▸
Bewegen nach ▸
Berechtigungen ▸
───────────────────────────────
Pfad kopieren
Ordnernamen kopieren
Weitere Kopieroptionen ▸
    Pfad mit ~ kopieren
    Pfad für Terminal kopieren
    „cd“-Befehl kopieren
    ───────────────────────────────
    Markdown-Link kopieren
```

„Neues Fenster“ öffnet den Ordner in einem zweiten Finder-Fenster in der Größe des aktuellen, direkt rechts daneben oder darunter. Bei einer App oder einer ausführbaren Datei steht oben „Als Administrator starten“. „Neue Datei“ fragt nach dem Namen, legt die Datei im Ordner an und wählt sie im Finder aus; es erscheint bei genau einem Ordner, in den du schreiben darfst, auch beim Fensterhintergrund. „Kopieren nach“ und „Bewegen nach“ zeigen die Zielordner, die in der App eingetragen sind, und darunter „Ziele bearbeiten …“, das die App öffnet. Im Untermenü „Berechtigungen“ zeigt ein gefüllter Kreis, welche Rechte die Auswahl bereits hat; „Ausführbar machen“ fehlt bei Ordnern. Statt „Terminal“ steht im Titel die App, die in FinderMenu eingestellt ist, etwa „In iTerm öffnen“; daneben erscheint ihr Symbol. Funktionen, die in der App ausgeschaltet sind, fehlen.

Liegt das Objekt in einem Git-Repository mit Remote auf github.com, steht unter „In Terminal öffnen“ außerdem der Eintrag `„name/Projekt“ auf GitHub öffnen` mit dem Symbol des Standardbrowsers. Das gilt für den Ordner des Repositorys, für alles darin und für den Fensterhintergrund.

### Die Liste in der App

Die App zeigt dieselben Funktionen in derselben Ordnung, jede mit einem Kästchen:

```text
Im Kontextmenü des Finders anzeigen:
☑ In Terminal öffnen
      Ordner öffnen mit: [Terminal ▾]  [Andere App …]
☑ Auf GitHub öffnen                    https://github.com/name/Projekt
☑ Neues Fenster ›
     ☑ Neues Fenster nebeneinander        Aktuelles Fenster links, neues rechts
     ☑ Neues Fenster übereinander         Aktuelles Fenster oben, neues unten
☑ Als Administrator starten            sudo …/TextEdit.app/Contents/MacOS/TextEdit im Terminal
☑ Neue Datei ›
     ☑ Neue Textdatei                     Ohne Titel.txt
     ☑ Neue Markdown-Datei                Ohne Titel.md
     …
☑ Symbolischen Link erstellen          Bericht.pdf Symlink → Bericht.pdf
☑ Kopieren nach                        In gewählte Ordner und Netzwerkfreigaben
      📁 Projekte   ~/Projekte                                      ⊖
      📁 Kunden     /Volumes/Austausch/Projekte/Kunden auf „nas.local“ ⊖
      [Ordner hinzufügen …]
☑ Bewegen nach                         In dieselben Ordner wie „Kopieren nach“
☑ Berechtigungen ›
     ☑ Ausführbar machen (chmod +x)       chmod +x Skript.sh
     ☑ Nicht mehr ausführbar (chmod -x)   chmod -x Skript.sh
     ☑ Eigentümer ›
          ☑ Eigentümer: Lesen & Schreiben   rw- (Ordner: rwx)
          …
☑ Pfad kopieren                        /Users/name/Documents/Bericht.pdf
☑ Dateinamen kopieren                  Bericht.pdf
   Weitere Kopieroptionen ›
     ☑ Dateinamen ohne Suffix kopieren   Bericht
     ☐ Pfad mit ~ kopieren               ~/Documents/Bericht.pdf
     …
```

---

## 2. Schnellstart: eine neue Funktion in sechs Schritten

Als Beispiel entsteht die Funktion **„Datei-URL kopieren“**. Sie kopiert etwa `file:///Users/name/Documents/Bericht.pdf` in die Zwischenablage.

### Schritt 1: Funktion anmelden

Ergänze in `Shared/MenuFunction.swift` einen Fall:

```swift
case copyFileURL
```

Der Name des Falls ist zugleich die Kennung, unter der die App speichert, ob die Funktion ausgeschaltet ist. Er darf sich deshalb später nicht mehr ändern.

Danach meldet der Compiler jede Stelle, an der der neue Fall noch fehlt. Ergänze ihn in den drei `switch`-Anweisungen von `MenuFunction`:

```swift
// in name:
case .copyFileURL:
    LocalizedStringResource("Copy File URL", table: "Shared", comment: "Name of a context menu function in the settings")

// in symbolName:
case .copyFileURL: "link.circle"

// in example:
case .copyFileURL:
    LocalizedStringResource("file:///Users/name/Report.pdf", table: "Shared", comment: "Example of a copied file URL; translate the file name")
```

- **`name`:** So heißt die Funktion in der App.
- **`symbolName`:** Das SF Symbol in der App und im Menü. Passende Namen findest du in der App [SF Symbols](https://developer.apple.com/sf-symbols/).
- **`example`:** Ein Beispiel für das Ergebnis, das die App in Schreibmaschinenschrift zeigt; `nil`, wenn es keins gibt.
- **`table: "Shared"`:** Damit landen die Texte im gemeinsamen Katalog `Shared/Shared.xcstrings` (siehe [Abschnitt 9](#9-übersetzung)).

Die übrigen Fehlermeldungen führen zu den Schritten 2 und 3.

### Schritt 2: Aktion schreiben

Wähle in Xcode im Projektnavigator den Ordner `FinderMenuExtension/Actions` aus. Lege dann mit **File ▸ New ▸ File from Template… ▸ Swift File** die Datei `CopyFileURLAction.swift` an:

```swift
import Foundation

/// Copies file URLs, e.g. `file:///Users/name/Documents/Report.pdf`, one per line.
struct CopyFileURLAction: CopyAction {
    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Copy File URL", comment: "Context menu item, one item selected")
        } else {
            String(localized: "Copy \(selection.count) File URLs", comment: "Context menu item, several items selected")
        }
    }

    func text(for selection: FinderSelection) -> String {
        selection.items.map(\.url.absoluteString).joined(separator: "\n")
    }
}
```

- **`CopyAction`:** Die Funktion kopiert nur Text. Du beschreibst ihn mit `text(for:)`, das Kopieren übernimmt das Protokoll.
- **`title(for:)`:** Der Menütext; er unterscheidet Ein- und Mehrzahl. Die Texte stehen auf Englisch im Code, die deutsche Übersetzung folgt in Schritt 5. Der Kommentar erklärt beim Übersetzen, wo der Text erscheint.
- **`text(for:)`:** Liefert eine Zeile pro Objekt, wie alle Kopierfunktionen.
- **`isAvailable(for:)`:** Fehlt hier, deshalb wird die Funktion immer angeboten. Wie du eine Funktion auf bestimmte Dateitypen oder Ordner beschränkst, steht in [Abschnitt 5](#5-funktionen-abhängig-von-dateityp-ordner-oder-ort).

`FinderMenuExtension` ist ein *synchronisierter Ordner*: Alles, was darin liegt, gehört automatisch zum Target **FinderMenuExtension** und zum Test-Target **FinderMenuTests**. Projekteinstellungen musst du nicht anpassen. Umgekehrt landet aber auch jede andere Datei aus diesem Ordner in beiden Targets. Notizen und Dokumentation gehören deshalb nach `Docs/`.

### Schritt 3: Aktion zuordnen

Ergänze in `FinderMenuExtension/MenuFunction+Action.swift`, welche Aktion die Funktion ausführt:

```swift
case .copyFileURL: CopyFileURLAction()
```

### Schritt 4: Im Menü platzieren

Trage die Funktion in `Shared/MenuLayout.swift` an der gewünschten Stelle ein, zum Beispiel im Untermenü nach dem Markdown-Link:

```swift
                .separator,
                .function(.copyMarkdownLink),
                .function(.copyFileURL),
            ]
```

Damit erscheint sie im Finder und in der Liste der App. Wie du Untermenüs und Trennlinien anordnest, beschreibt [Abschnitt 6](#6-funktionen-in-untermenüs-zusammenfassen).

### Schritt 5: Übersetzen

Baue das Projekt in Xcode (⌘B). Xcode trägt die neuen Texte dabei in die Kataloge ein:

- Name und Beispiel („Copy File URL“, „file:///Users/name/Report.pdf“) in `Shared/Shared.xcstrings`.
- Die Menütitel („Copy File URL“, „Copy %lld File URLs“) in `FinderMenuExtension/Localizable.xcstrings`.

Öffne die Kataloge, wähle in der Sprachliste **German** und trage die Übersetzungen ein, etwa „Datei-URL kopieren“, „%lld Datei-URLs kopieren“ und als Beispiel „file:///Users/name/Bericht.pdf“. Mehr dazu in [Abschnitt 9](#9-übersetzung).

### Schritt 6: Ausprobieren

Titel und kopierten Text prüfst du mit einem Test und ⌘U, siehe [Abschnitt 10.1](#101-automatische-tests). Einige Tests zählen alle Funktionen in Menüreihenfolge auf; sie schlagen fehl, bis du die neue Funktion dort ergänzt. Ohne Test geht es mit einem kleinen Skript, siehe [Abschnitt 10.2](#102-ohne-finder-ausprobieren). Im Finder selbst startest du das Schema **FinderMenu** (⌘R), startest den Finder neu (`killall Finder`) und klickst eine Datei mit der rechten Maustaste an. Die App zeigt die neue Funktion mit eingeschaltetem Kästchen.

---

## 3. `MenuFunction`, `FinderAction` und `CopyAction`

### `MenuFunction`

`MenuFunction` beschreibt, *welche* Funktionen es gibt und wie sie heißen. Weil der Typ in `Shared/` liegt, kennen ihn App und Erweiterung.

| Eigenschaft | Zweck |
|---|---|
| Fall und `rawValue` | Kennung der Funktion, z. B. `copyPath`; unter ihr speichert die App, ob die Funktion ausgeschaltet ist |
| `name` | Name in der App, aus der Tabelle `Shared` |
| `symbolName` | SF Symbol in der App und im Menü |
| `example` | Beispiel für das Ergebnis, das die App zeigt; `nil`, wenn es keins gibt |
| `action` | Die Aktion, die die Funktion ausführt; nur in der Erweiterung (`MenuFunction+Action.swift`) |

### `FinderAction`

Die Aktion beschreibt, *was* eine Funktion tut. Jede Aktion ist ein `struct`, das `FinderAction` erfüllt:

| Anforderung | Zweck | Pflicht |
|---|---|---|
| `isAvailable(for:)` | Ob die Funktion für diese Auswahl angeboten wird | nein; ohne eigene Implementierung wird die Funktion immer angeboten |
| `title(for:)` | Menütext; darf von der Auswahl abhängen | ja |
| `image(for:)` | Bild statt des SF Symbols, etwa das Symbol einer App | nein; ohne eigene Implementierung erscheint `symbolName` der Funktion |
| `perform(on:)` | Führt die Funktion aus | ja, bei `CopyAction` und `HelperAction` schon vorhanden |
| `variants(for:)` | Mehrere Menüeinträge in einem Untermenü statt einem, siehe unten | nein; ohne eigene Implementierung `nil`, also ein Eintrag |
| `perform(on:variant:)` | Führt eine der Varianten aus | nein; ohne eigene Implementierung wie `perform(on:)` |

`CopyAction` erweitert `FinderAction` für Funktionen, die Text kopieren. Statt `perform(on:)` implementierst du dort `text(for:)`. Das mitgelieferte `perform(on:)` legt diesen Text mit `Clipboard.copy(_:)` in die Zwischenablage. So bleiben Kopierfunktionen kurz und lassen sich testen, ohne die Zwischenablage anzufassen.

### Funktionen, die Dateien ändern: `HelperAction`

Legt eine Funktion Dateien an oder ändert sie, erfüllt ihre Aktion `HelperAction` (in `FinderMenuExtension/HelperClient.swift`). Sie beschreibt wie jede Aktion, wann sie angeboten wird und wie sie heißt; statt `perform(on:)` nennt sie nur ihre Funktion. Das mitgelieferte `perform(on:)` legt einen Auftrag mit den Pfaden der Auswahl ab und startet FinderMenuHelper. Was der Helper damit macht, steht in einem `case` in `FinderMenuHelper/HelperOperations.swift`. Am Beispiel „Symbolischen Link erstellen“:

```swift
// FinderMenuExtension/Actions/MakeSymbolicLinkAction.swift
struct MakeSymbolicLinkAction: HelperAction {
    let function = MenuFunction.makeSymbolicLink

    func isAvailable(for selection: FinderSelection) -> Bool {
        !selection.isEmpty && !selection.isTargetedFolder
            && selection.items.allSatisfy { $0.exists && !$0.isOnReadOnlyVolume && $0.path != "/" }
    }

    func title(for selection: FinderSelection) -> String {
        if selection.count == 1 {
            String(localized: "Make Symbolic Link", comment: "Context menu item, one item selected")
        } else {
            String(localized: "Make \(selection.count) Symbolic Links", comment: "Context menu item, several items selected")
        }
    }
}

// FinderMenuHelper/HelperOperations.swift, in run(_:)
case .makeSymbolicLink:
    return try SymbolicLinks.make(for: items)
```

- **`items`:** Die Pfade der Auswahl als `[URL]`.
- **Rückgabewert:** Dateien und Ordner, die der Finder danach auswählen soll, etwa neue Links; ein leeres Array, wenn es nichts zu zeigen gibt.
- **`argument(for:)`:** Braucht der Helper mehr als die Pfade, etwa einen Zielordner, liefert die Aktion es hier als Text. Ohne eigene Implementierung ist es `nil`.
- **Fehler:** Wirft der `case` einen Fehler, zeigt der Helper ihn in einem Dialog (`ErrorAlert`) und schreibt ihn ins Protokoll. Die Meldungen von `FileManager` sind bereits übersetzt und für Menschen formuliert.
- **Freie Namen:** `FileNames.freeURL(in:name:pathExtension:)` liefert einen Namen, den es im Ordner noch nicht gibt, und nummeriert wie der Finder („Ohne Titel 2.txt“).
- **Texte des Helpers**, etwa Dateinamen oder Fehlermeldungen, stehen in `FinderMenuHelper/Localizable.xcstrings`.
- **Dialoge:** Fragt der Helper etwas, etwa nach einem Namen, liefert die Aktion `activatesHelper = true`. Dann holt macOS den Helper beim Start nach vorn, sonst startet er im Hintergrund. `NewFileAction` und `NameDialog` zeigen, wie das geht; im `case` kommt der Dialog über den Parameter `askName` von `run(_:askName:)`, den Tests durch eine feste Antwort ersetzen.
- **Zustand zeigen:** Häkchen (`state`) gehen in der Kopie des Menüs verloren, die der Finder anzeigt. `PermissionAction` zeigt den Zustand deshalb über `image(for:)`: ein gefüllter Kreis für die Rechte, die alle ausgewählten Objekte schon haben, sonst ein leerer.
- **Warum der Umweg** nötig ist, steht in [Abschnitt 8](#dateien-ändern-nur-über-findermenuhelper).

### Mehrere Menüeinträge: Varianten

Manche Funktionen haben mehrere Einträge, deren Zahl erst beim Rechtsklick feststeht, etwa einen pro Zielordner bei „Kopieren nach“ und „Bewegen nach“. Dafür liefert die Aktion mit `variants(for:)` eine Liste von `ActionVariant`s, jeweils mit `index`, `title` und `image`; `ActionVariant.separator` trennt Gruppen. `MenuBuilder` macht daraus ein Untermenü mit dem Titel von `title(for:)`. Wählt man einen Eintrag, ruft die Erweiterung `perform(on:variant:)` mit dessen `index` auf:

```swift
// FinderMenuExtension/Actions/TransferAction.swift, gekürzt
func variants(for selection: FinderSelection) -> [ActionVariant]? {
    let destinations = SharedSettings.load(from: settingsURL).destinations
    var variants = destinations.prefix(Self.editVariant).enumerated().map { index, destination in
        ActionVariant(index: index, title: Self.title(of: destination, among: destinations), image: Self.image(of: destination))
    }
    variants.append(.separator)
    variants.append(ActionVariant(index: Self.editVariant, title: String(localized: "Edit Destinations…", comment: "…"), image: …))
    return variants
}

func perform(on selection: FinderSelection, variant index: Int) {
    // index ist der eines Zielordners oder editVariant
}
```

- **Indizes** reichen von 0 bis 998, denn der Tag hat Platz für 999 Varianten (siehe „Warum Tags?“ in [Abschnitt 1](#was-bei-einem-rechtsklick-passiert)).
- **Zwischen Menü und Auswahl** kann sich die Liste ändern, etwa wenn in der App ein Ordner wegfällt. Prüfe den Index deshalb in `perform(on:variant:)`.
- **Ohne Einträge** (nur Trennlinien oder eine leere Liste) erscheint die Funktion nicht.

### Regeln

- **Schnell bleiben.** `isAvailable(for:)`, `title(for:)` und `image(for:)` laufen bei jedem Rechtsklick, und zwar für jede Funktion. Verwende von den ausgewählten Dateien nur die Angaben aus `FinderItem` (siehe [Abschnitt 4](#4-die-auswahl-finderselection-und-finderitem)): keine Dateiinhalte, kein Netzwerk. Kleine Dateien wie die [Einstellungen](#einstellungen-zwischen-app-und-erweiterung-teilen) oder die Git-Konfiguration eines Repositorys zu lesen ist in Ordnung. Wie das auch bei Tausenden ausgewählten Objekten schnell bleibt, zeigt `OpenOnGitHubAction`.
- **Keinen Zustand speichern.** Aktionen werden bei Bedarf neu angelegt und dürfen sich nichts merken; das Protokoll verlangt deshalb `Sendable`. Konstanten sind in Ordnung, veränderliche Eigenschaften nicht.
- **Keine Fenster.** Die Erweiterung hat keine eigene Oberfläche. Funktionen arbeiten still, und das Ergebnis landet zum Beispiel in der Zwischenablage oder in einer anderen App. Nur FinderMenuHelper meldet Fehler in einem Dialog.
- **Längere Arbeit auslagern.** `perform(on:)` bekommt die Auswahl als Wert, der auch später gültig bleibt. Dauert eine Funktion länger, verlagere die Arbeit mit `Task.detached { … }` in den Hintergrund, damit die Erweiterung weiter auf Rechtsklicks reagiert.
- **Probleme protokollieren**, statt sie zu verschlucken, mit `Logger` (siehe [Abschnitt 10.4](#104-protokoll-lesen)).
- **Sandbox beachten.** Was eine Funktion darf und was nicht, steht in [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist). Dateien ändert die Erweiterung nie selbst, sondern über FinderMenuHelper.

### Beispiel: eine Aktion, die nicht kopiert

Ein vollständiges Beispiel aus dem Projekt ist `OpenInTerminalAction`: Sie liest die eingestellte Terminal-App aus den [Einstellungen](#einstellungen-zwischen-app-und-erweiterung-teilen), nennt sie im Titel, zeigt ihr Symbol über `image(for:)` und übergibt die Ordner mit `NSWorkspace` an die App.

Ein zweites Beispiel ist `OpenOnGitHubAction`: Sie ermittelt über `GitHubRepository` aus der Git-Konfiguration, zu welchem Repository auf github.com die Auswahl gehört, nennt es im Titel und öffnet seine Seite mit `NSWorkspace` im Standardbrowser.

Kürzer ist die folgende Aktion. Sie öffnet eine Webseite, die eine Dateiendung erklärt, erscheint nur, wenn genau eine Datei mit Endung ausgewählt ist, und nennt die Endung im Titel:

```swift
import AppKit

/// Opens a web page that explains the file's extension, e.g. for `.heic` files.
/// Only offered for a single file that has an extension.
struct LookUpExtensionAction: FinderAction {
    func isAvailable(for selection: FinderSelection) -> Bool {
        guard let item = selection.singleItem else { return false }
        return !item.isFolder && !item.url.pathExtension.isEmpty
    }

    func title(for selection: FinderSelection) -> String {
        let fileExtension = selection.singleItem?.url.pathExtension.lowercased() ?? ""
        return String(localized: "Look Up “.\(fileExtension)” Online", comment: "Context menu item; the placeholder is a file extension such as pdf")
    }

    func perform(on selection: FinderSelection) {
        guard let fileExtension = selection.singleItem?.url.pathExtension.lowercased(),
              let url = URL(string: "https://fileinfo.com/extension/")?.appending(path: fileExtension)
        else { return }
        NSWorkspace.shared.open(url)
    }
}
```

Wie jede Aktion braucht sie dazu einen Fall in `MenuFunction`, eine Zuordnung und einen Platz im Layout (Schritte 1, 3 und 4 im [Schnellstart](#2-schnellstart-eine-neue-funktion-in-sechs-schritten)). `import AppKit` ist nötig, weil `NSWorkspace` zu AppKit gehört. Das Projekt verlangt, dass jede Datei die Module importiert, deren Typen sie verwendet (Build-Einstellung `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY`). Der Platzhalter `\(fileExtension)` erscheint im String-Katalog als `%@`.

---

## 4. Die Auswahl: `FinderSelection` und `FinderItem`

### Was ausgewählt ist

| Rechtsklick auf … | `FIMenuKind` | Inhalt der Auswahl |
|---|---|---|
| eine oder mehrere Dateien oder Ordner | `.contextualMenuForItems` | alle markierten Objekte |
| den Hintergrund eines Finder-Fensters | `.contextualMenuForContainer` | der Ordner, den das Fenster zeigt |
| einen Eintrag der Seitenleiste | `.contextualMenuForSidebar` | der Ordner dieses Eintrags |

Ein Rechtsklick auf den Fensterhintergrund verhält sich also wie ein Rechtsklick auf den angezeigten Ordner. Ob die Auswahl aus markierten Objekten besteht oder aus dem Ordner eines Fensters oder Seitenleisteneintrags, sagt `isTargetedFolder`. „Symbolischen Link erstellen“ nutzt das: Ein Link auf den Ordner eines Fensters landete außerhalb des Fensters.

### `FinderSelection`

| Eigenschaft | Bedeutung |
|---|---|
| `items` | Die ausgewählten Objekte als `[FinderItem]` |
| `isTargetedFolder` | `true`, wenn das Menü zum Ordner eines Fensterhintergrunds oder eines Seitenleisteneintrags gehört statt zu markierten Objekten |
| `count`, `isEmpty` | Anzahl der Objekte |
| `singleItem` | Das Objekt, wenn genau eines ausgewählt ist, sonst `nil` |
| `containsFolders` | Mindestens ein Ordner ist dabei |
| `containsOnlyFolders` | Alle Objekte sind Ordner |
| `containsOnlyFiles` | Alle Objekte sind Dateien; Pakete wie Apps zählen als Dateien |
| `allConform(to:)` | Alle Objekte haben den angegebenen Typ oder einen Untertyp davon, z. B. `.image` |

### `FinderItem`

| Eigenschaft | Beispiel und Bedeutung |
|---|---|
| `url` | `file:///Users/name/Documents/Bericht.pdf` |
| `path` | `/Users/name/Documents/Bericht.pdf`; bei Ordnern ohne `/` am Ende |
| `name` | `Bericht.pdf` |
| `nameWithoutExtension` | `Bericht`. Aus `archiv.tar.gz` wird `archiv.tar`; `README` und `.gitignore` bleiben unverändert |
| `isFolder` | `true` für Ordner und symbolische Links auf Ordner, `false` für Dateien und Pakete |
| `contentType` | Der Typ als `UTType?`, z. B. `.pdf`; bei symbolischen Links der Typ des Ziels |
| `conforms(to:)` | Prüft den Typ einschließlich der Obertypen: Ein JPEG ist auch ein `.image` |
| `exists` | `false`, wenn das Objekt nicht existiert oder ein symbolischer Link ins Leere zeigt |
| `isDirectory` | `true` für Ordner und Pakete; anders als `isFolder` zählen Apps hier als Ordner, denn auf der Festplatte sind sie welche |
| `permissions` | Die POSIX-Rechte, z. B. `0o644`; bei symbolischen Links die des Ziels; `nil`, wenn das Objekt nicht existiert |
| `isWritable` | `true`, wenn der Benutzer das Objekt ändern darf, bei Ordnern: darin anlegen. Berechnet aus Eigentümer, Gruppe und POSIX-Rechten, weil `access(2)` in der Sandbox ohnehin „nein“ sagt; ACLs zählen nicht |
| `isOwnedByCurrentUser` | `true`, wenn das Objekt dem angemeldeten Benutzer gehört, der deshalb seine Rechte ändern darf |
| `isOnReadOnlyVolume` | `true` auf schreibgeschützten Volumes wie dem Systemvolume oder einem Disk-Image. Ermittelt über `statfs`, denn `volumeIsReadOnlyKey` meldet das Systemvolume als beschreibbar |

Dabei gilt:

- **Pakete** wie Apps, RTFD-Dokumente oder die Fotos-Mediathek sind technisch Ordner, der Finder zeigt sie aber als Datei. `FinderItem` hält es genauso: `isFolder` ist `false`.
- **Symbolische Links** behalten ihren eigenen Pfad und Namen; Typ und `isFolder` stammen vom Ziel.
- **Metadaten:** Alle Angaben stammen aus den Metadaten der Datei (`URLResourceValues`), die die Sandbox überall lesen darf. Lassen sie sich nicht lesen, etwa weil die Datei nicht existiert, wertet `FinderItem` die URL aus: Ein `/` am Ende bedeutet Ordner, und der Typ ergibt sich aus der Endung.

### Weitere Metadaten ergänzen

Braucht eine Aktion weitere Angaben, ergänze sie in `FinderItem`. Beispiel Dateigröße:

```swift
/// The file size in bytes; `nil` for folders.
let fileSize: Int?

init(url: URL) {
    self.url = url
    let values = try? url.resolvingSymlinksInPath()
        .resourceValues(forKeys: [.isDirectoryKey, .isPackageKey, .contentTypeKey, .fileSizeKey])
    // … isFolder und contentType wie bisher …
    fileSize = values?.fileSize
}
```

Danach steht die Größe in jeder Aktion zur Verfügung, etwa für `selection.items.allSatisfy { ($0.fileSize ?? 0) < 100_000_000 }`. Weitere nützliche Schlüssel sind `.contentModificationDateKey`, `.creationDateKey` und `.isHiddenKey`. Sie gehören ebenfalls zu den Metadaten und sind in der Sandbox erlaubt.

---

## 5. Funktionen abhängig von Dateityp, Ordner oder Ort

Ob eine Funktion im Menü erscheint, entscheidet die Methode `isAvailable(for:)` ihrer Aktion:

```swift
func isAvailable(for selection: FinderSelection) -> Bool {
    selection.allConform(to: .image)
}
```

Typische Bedingungen:

```swift
// Nur Ordner
selection.containsOnlyFolders

// Nur Dateien (Apps und andere Pakete zählen als Dateien)
selection.containsOnlyFiles

// Genau ein Objekt bzw. genau ein Ordner
selection.singleItem != nil
selection.singleItem?.isFolder == true

// Höchstens 20 Objekte
selection.count <= 20

// Nur Bilder (JPEG, PNG, HEIC, RAW …)
selection.allConform(to: .image)

// Mindestens ein PDF
selection.items.contains { $0.conforms(to: .pdf) }

// Nur Filme oder nur Audiodateien
selection.allConform(to: .movie) || selection.allConform(to: .audio)

// Nur Apps
selection.allConform(to: .application)

// Bestimmte Endungen, unabhängig vom Typ
selection.items.allSatisfy { ["heic", "heif"].contains($0.url.pathExtension.lowercased()) }

// Nur in einem bestimmten Ordner, z. B. ~/Projekte
selection.items.allSatisfy { $0.path.hasPrefix(HomeDirectory.path + "/Projekte/") }

// Nur auf externen Volumes
selection.items.allSatisfy { $0.path.hasPrefix("/Volumes/") }
```

Für Ordner im Benutzerordner immer `HomeDirectory.path` verwenden, nie `FileManager.default.homeDirectoryForCurrentUser` (siehe [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)).

### Häufige Typen

Die Typen stammen aus `UniformTypeIdentifiers`; die Datei braucht dafür `import UniformTypeIdentifiers`.

| Typ | Umfasst zum Beispiel |
|---|---|
| `.image` | JPEG, PNG, HEIC, GIF, SVG, RAW-Formate |
| `.movie` | MOV, MP4 |
| `.audio` | MP3, M4A, WAV |
| `.pdf` | PDF |
| `.text` | alle Textformate: TXT, Markdown, HTML, RTF, JSON, XML, CSV, Quelltext |
| `.plainText` | reiner Text: TXT, Markdown, Quelltext |
| `.sourceCode` | Quelltext wie Swift, Python oder Shell-Skripte; JSON zählt nicht dazu |
| `.json` | JSON, auch String-Kataloge (`.xcstrings`) |
| `.archive` | ZIP, TAR, GZ, 7z, aber auch Disk-Images (DMG) |
| `.diskImage` | DMG, ISO |
| `.spreadsheet` | Numbers, Excel; CSV zählt nicht dazu |
| `.presentation` | Keynote, PowerPoint |
| `.application` | Apps |
| `.folder` | Ordner |
| `.package` | Pakete wie Apps oder RTFD-Dokumente |

Tipps:

- **Typen statt Endungen prüfen.** `conforms(to: .jpeg)` erfasst `.jpg`, `.jpeg` und `.JPG`, `conforms(to: .image)` sogar alle Bildformate.
- **Unbekannte Endungen.** Für Endungen, die macOS nicht kennt, gibt es nur einen dynamischen Typ (`dyn.…`), der zu keinem anderen Typ passt. Dann hilft der Vergleich der Endung wie im Beispiel oben.
- **Typ einer Datei nachschlagen.** Im Terminal zeigt `mdls -name kMDItemContentType -name kMDItemContentTypeTree <Datei>` den Typ einer Datei und alle Obertypen.

### Titel und Ergebnis an die Auswahl anpassen

Nicht nur die Verfügbarkeit, auch Titel und Ergebnis dürfen von der Auswahl abhängen. Zwei vorhandene Beispiele:

- `CopyNameAction` heißt je nach Auswahl „Dateinamen kopieren“, „Ordnernamen kopieren“ oder „3 Namen kopieren“.
- `CopyMarkdownLinkAction` macht aus Bildern eingebettete Bilder (`![Foto.jpg](…)`) und aus allem anderen Links (`[Bericht.pdf](…)`). Sind nur Bilder ausgewählt, lautet der Titel „Markdown-Bild kopieren“:

```swift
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
```

---

## 6. Funktionen in Untermenüs zusammenfassen

`MenuLayout.entries` in `Shared/MenuLayout.swift` beschreibt das Menü als Baum aus drei Bausteinen (definiert in `Shared/MenuEntry.swift`):

| Baustein | Ergebnis im Menü |
|---|---|
| `.function(.copyPath)` | ein Menüeintrag für die Funktion |
| `.submenu(Titel, symbolName: …, entries: [ … ])` | ein Eintrag mit Untermenü, darin wieder beliebige Bausteine |
| `.separator` | eine Trennlinie |

Die App baut ihre Liste aus demselben Baum: Untermenüs erscheinen dort als eingerückte Gruppe unter ihrem Titel, Trennlinien bleiben unsichtbar.

### Das aktuelle Layout

```swift
nonisolated enum MenuLayout {
    static let entries: [MenuEntry] = [
        .function(.openInTerminal),
        .function(.openOnGitHub),
        .submenu(
            LocalizedStringResource("New Window", table: "Shared", comment: "Context menu item that opens a submenu with ways to open the folder in a new Finder window"),
            symbolName: "macwindow.on.rectangle",
            entries: [
                .function(.openWindowSideBySide),
                .function(.openWindowStacked),
            ]
        ),
        .function(.launchAsAdministrator),
        .separator,
        .submenu(
            LocalizedStringResource("New File", table: "Shared", comment: "Context menu item that opens a submenu with kinds of files to create"),
            symbolName: "doc.badge.plus",
            entries: [
                .function(.newTextFile),
                .function(.newMarkdownFile),
                .function(.newShellScript),
                .function(.newEmptyFile),
            ]
        ),
        .function(.makeSymbolicLink),
        .function(.copyToFolder),
        .function(.moveToFolder),
        .submenu(
            LocalizedStringResource("Permissions", table: "Shared", comment: "Context menu item that opens a submenu with functions that change permissions"),
            symbolName: "lock",
            entries: [
                .function(.makeExecutable),
                .function(.removeExecutable),
                .separator,
                .submenu(
                    LocalizedStringResource("Owner", table: "Shared", comment: "Submenu of the permissions submenu that sets what the owner may do"),
                    symbolName: "person",
                    entries: [
                        .function(.ownerReadWrite),
                        .function(.ownerReadOnly),
                        .function(.ownerNoAccess),
                    ]
                ),
                .submenu(
                    LocalizedStringResource("Group", table: "Shared", comment: "Submenu of the permissions submenu that sets what the group may do"),
                    symbolName: "person.2",
                    entries: [
                        .function(.groupReadWrite),
                        .function(.groupReadOnly),
                        .function(.groupNoAccess),
                    ]
                ),
                .submenu(
                    LocalizedStringResource("Everyone", table: "Shared", comment: "Submenu of the permissions submenu that sets what everyone else may do"),
                    symbolName: "person.3",
                    entries: [
                        .function(.everyoneReadWrite),
                        .function(.everyoneReadOnly),
                        .function(.everyoneNoAccess),
                    ]
                ),
            ]
        ),
        .separator,
        .function(.copyPath),
        .function(.copyName),
        .submenu(
            LocalizedStringResource("More Copy Options", table: "Shared", comment: "Context menu item that opens a submenu with further copy functions"),
            symbolName: "ellipsis.circle",
            entries: [
                .function(.copyNameWithoutExtension),
                .separator,
                .function(.copyHomeRelativePath),
                .function(.copyTerminalPath),
                .function(.copyChangeDirectoryCommand),
                .separator,
                .function(.copyMarkdownLink),
            ]
        ),
    ]
    …
}
```

Oben stehen die Funktionen zum Öffnen und Starten, darunter die Funktionen, die Dateien anlegen oder ändern: das Untermenü „Neue Datei“, der symbolische Link und das Untermenü „Berechtigungen“ und seinen drei Untermenüs für Eigentümer, Gruppe und alle anderen, dann die beiden meistgenutzten Kopierfunktionen; alle weiteren Kopierfunktionen stehen im Untermenü „Weitere Kopieroptionen“. Eine Trennlinie verschwindet von selbst, wenn eine Gruppe leer bleibt, etwa die Funktionen zum Öffnen bei einer Datei außerhalb eines Repositorys. Ein Untermenü braucht einen Titel als `LocalizedStringResource` aus der Tabelle `Shared` und ein SF Symbol.

### Was automatisch passiert

- Funktionen, die in der App ausgeschaltet oder für die Auswahl nicht verfügbar sind, fehlen.
- Ein Untermenü, in dem keine Funktion erscheint, fehlt ganz. So entstehen typabhängige Untermenüs von selbst (Variante D), und ein Untermenü verschwindet, wenn alle seine Funktionen ausgeschaltet sind.
- Trennlinien am Anfang und Ende eines Menüs fallen weg, ebenso doppelte Trennlinien. Du kannst Gruppen also großzügig trennen, auch wenn einzelne Funktionen fehlen.
- Ein Untermenü bleibt ein Untermenü, auch wenn nur ein Eintrag darin übrig bleibt.
- Die Reihenfolge im Menü und in der App entspricht der Reihenfolge in `entries`.

Die folgenden Varianten zeigen den Aufbau mit einigen Funktionen; `// …` steht für die übrigen. Übernimmst du eine Variante, muss jede Funktion genau einmal darin stehen, sonst fehlt sie im Menü und in der App.

### Variante A: alle Funktionen in einem Untermenü

Soll FinderMenu im Kontextmenü nur eine einzige Zeile belegen, kommt alles in ein Untermenü:

```swift
static let entries: [MenuEntry] = [
    .submenu(
        LocalizedStringResource("FinderMenu", table: "Shared", comment: "Context menu item that opens a submenu with all FinderMenu functions"),
        symbolName: "contextualmenu.and.cursorarrow",
        entries: [
            .function(.openInTerminal),
            .function(.openOnGitHub),
            .separator,
            .function(.makeSymbolicLink),
            .separator,
            .function(.copyPath),
            .function(.copyName),
            // …
        ]
    ),
]
```

Bei einer Datei im Benutzerordner:

```text
FinderMenu ▸
    Symbolischen Link erstellen
    ───────────────────────────────
    Pfad kopieren
    Dateinamen kopieren
    …
```

„FinderMenu“ ist ein Name. Im String-Katalog trägst du deshalb als deutsche Übersetzung ebenfalls „FinderMenu“ ein oder lässt sie leer; dann erscheint der englische Text.

### Variante B: Untermenüs nach Themen

```swift
static let entries: [MenuEntry] = [
    .function(.copyPath),
    .function(.copyName),
    .submenu(
        LocalizedStringResource("Terminal", table: "Shared", comment: "Context menu item that opens a submenu with Terminal functions"),
        symbolName: "terminal",
        entries: [
            .function(.openInTerminal),
            .separator,
            .function(.copyTerminalPath),
            .function(.copyChangeDirectoryCommand),
        ]
    ),
    .submenu(
        LocalizedStringResource("More Copy Options", table: "Shared", comment: "Context menu item that opens a submenu with further copy functions"),
        symbolName: "ellipsis.circle",
        entries: [
            .function(.copyNameWithoutExtension),
            .function(.copyHomeRelativePath),
            .function(.copyMarkdownLink),
        ]
    ),
    // …
]
```

Bei einem Ordner im Benutzerordner:

```text
Pfad kopieren
Ordnernamen kopieren
Terminal ▸
    In Terminal öffnen
    ───────────────────────────────
    Pfad für Terminal kopieren
    „cd“-Befehl kopieren
Weitere Kopieroptionen ▸
    Pfad mit ~ kopieren
    Markdown-Link kopieren
…
```

### Variante C: verschachtelte Untermenüs

Untermenüs dürfen selbst Untermenüs enthalten. Hier liegt alles in einem Untermenü „FinderMenu“, darin sind die Funktionen nach Themen gruppiert:

```swift
static let entries: [MenuEntry] = [
    .submenu(
        LocalizedStringResource("FinderMenu", table: "Shared", comment: "Context menu item that opens a submenu with all FinderMenu functions"),
        symbolName: "contextualmenu.and.cursorarrow",
        entries: [
            .function(.copyPath),
            .function(.copyName),
            .separator,
            .submenu(
                LocalizedStringResource("Terminal", table: "Shared", comment: "Context menu item that opens a submenu with Terminal functions"),
                symbolName: "terminal",
                entries: [
                    .function(.openInTerminal),
                    .function(.copyTerminalPath),
                    .function(.copyChangeDirectoryCommand),
                ]
            ),
            .submenu(
                LocalizedStringResource("More Copy Options", table: "Shared", comment: "Context menu item that opens a submenu with further copy functions"),
                symbolName: "ellipsis.circle",
                entries: [
                    .function(.copyNameWithoutExtension),
                    .function(.copyHomeRelativePath),
                    .function(.copyMarkdownLink),
                ]
            ),
            // …
        ]
    ),
]
```

Mehr als zwei Ebenen machen das Menü allerdings mühsam.

### Variante D: Untermenü nur für bestimmte Dateitypen

Ein Untermenü erscheint nur, wenn mindestens eine Funktion darin erscheint. „In Terminal öffnen“ und den cd-Befehl gibt es nur für Ordner. Ein Untermenü mit genau diesen beiden zeigt der Finder deshalb nur bei Ordnern:

```swift
.submenu(
    LocalizedStringResource("Folder", table: "Shared", comment: "Context menu item that opens a submenu with functions for folders"),
    symbolName: "folder",
    entries: [
        .function(.openInTerminal),
        .function(.copyChangeDirectoryCommand),
    ]
),
```

Nach demselben Muster lässt sich ein Untermenü für Bilder anlegen, dessen Aktionen mit `selection.allConform(to: .image)` nur für Bilder verfügbar sind.

### Variante E: ohne Untermenü

```swift
static let entries: [MenuEntry] = [
    .function(.openInTerminal),
    .function(.openOnGitHub),
    .separator,
    .function(.makeSymbolicLink),
    .separator,
    .function(.copyPath),
    .function(.copyName),
    .separator,
    .function(.copyNameWithoutExtension),
    .function(.copyHomeRelativePath),
    .function(.copyTerminalPath),
    .function(.copyChangeDirectoryCommand),
    .function(.copyMarkdownLink),
    // …
]
```

### Wie es technisch funktioniert

- `MenuBuilder` erzeugt für `.submenu` einen Menüeintrag mit eigenem `NSMenu`. Den Titel übersetzt es mit `String(localized:)`. Der Eintrag selbst hat keinen Tag und löst keine Funktion aus.
- Der Tag eines Funktionseintrags enthält die Position der Funktion in `MenuFunction.allCases`, nicht ihren Platz im Menü. `runAction(_:)` findet die Funktion deshalb unabhängig davon, wo und wie tief sie im Layout steht.
- Beim Umbauen des Menüs ist deshalb nichts weiter zu tun, weder in der Erweiterung noch in der App.

### Empfehlungen

- Häufig genutzte Funktionen gehören direkt ins Kontextmenü, seltenere ins Untermenü. Das Kontextmenü des Finders ist ohnehin lang.
- Untermenüs nach Themen benennen („Weitere Kopieroptionen“, „Terminal“, „Ordner“), Funktionstitel dagegen vollständig lassen („Pfad für Terminal kopieren“). Dann bleiben sie verständlich, wenn du sie später verschiebst.
- Neue Untermenü-Titel mit `table: "Shared"` und Kommentar anlegen und in `Shared/Shared.xcstrings` übersetzen.

---

## 7. Funktionen ein- und ausschalten

In der App hat jede Funktion ein Kästchen. Ist es aus, fehlt die Funktion im Kontextmenü, und zwar ab dem nächsten Rechtsklick, ohne Neustart von Finder oder Erweiterung. Neue Funktionen sind eingeschaltet, bis jemand sie ausschaltet.

### So funktioniert es

- **Speichern:** `SharedSettings.hiddenFunctions` enthält die Kennungen (`rawValue`) der ausgeschalteten Funktionen, etwa `["copyHomeRelativePath"]`. Gelesen und geändert wird die Liste über `isVisible(_:)` und `setVisible(_:for:)`.
- **Menü:** `MenuBuilder` überspringt ausgeschaltete Funktionen, bevor er ihre Aktion fragt. Sind alle Funktionen eines Untermenüs aus, verschwindet das Untermenü.
- **App:** `FunctionSettingsView` baut die Liste aus `MenuLayout.entries` und zeigt für jede Funktion `name`, `symbolName` und `example` aus `MenuFunction`. `SettingsStore` speichert jede Änderung sofort mit `SharedSettings.update { … }`; das liest die Datei vorher neu, damit keine andere Einstellung verloren geht.
- **Kennungen:** Die Kennung ist der Name des Falls in `MenuFunction`. Benennst du einen Fall um, gilt die Funktion als neu und ist wieder eingeschaltet. Kennungen entfernter Funktionen in den Einstellungen werden ignoriert.

Untermenüs haben in der Liste ein eigenes Kästchen. Es schaltet alle Funktionen darin auf einmal ein oder aus und zeigt einen Strich, wenn nur einige eingeschaltet sind (`SubmenuToggle` in `FinderMenu/FunctionSettingsView.swift`). Die Liste scrollt, und das Fenster lässt sich in der Höhe ändern.

### Eigene Einstellungen unter einer Funktion

„In Terminal öffnen“ zeigt unter seinem Kästchen zusätzlich die Auswahl der Terminal-App (`TerminalPicker`), „Kopieren nach“ die Liste der Zielordner (`DestinationFoldersEditor`). Solche Zusätze stehen in `FunctionToggle` in `FinderMenu/FunctionSettingsView.swift`:

```swift
if function == .openInTerminal {
    TerminalPicker()
        .padding(.leading, 56)
        .disabled(!store.settings.isVisible(function))
}
```

Braucht eine andere Funktion eigene Einstellungen, ergänze dort einen weiteren Fall mit einer eigenen View, und speichere die Werte wie in [Einstellungen zwischen App und Erweiterung teilen](#einstellungen-zwischen-app-und-erweiterung-teilen) beschrieben.

---

## 8. Was in der Sandbox möglich ist

Finder-Sync-Erweiterungen müssen in der App Sandbox laufen. Die Erweiterung darf deshalb weniger als ein normales Programm. Ohne zusätzliche Berechtigung darf sie nur ihren eigenen Container und allgemein lesbare Systemorte lesen; Dokumente im Benutzerordner gehören nicht dazu.

| Ohne Weiteres möglich | Mit zusätzlicher Berechtigung | Nur über FinderMenuHelper |
|---|---|---|
| Metadaten lesen: Typ, Ordner oder Datei, Größe, Datumsangaben | Dateiinhalte lesen, z. B. für Prüfsummen, Bildgrößen oder Textauszüge | Dateien anlegen, kopieren, verschieben, umbenennen oder löschen |
| Pfade und Namen verarbeiten | Ordnerinhalte auflisten | Berechtigungen ändern |
| Text in die Zwischenablage schreiben | Dateien oder Ordner in anderen Apps öffnen, z. B. einen Ordner im Terminal | Symbolische Links anlegen |
| Webseiten im Browser öffnen | Andere Apps per AppleScript steuern | Andere Apps per AppleScript steuern, nach einmaliger Erlaubnis |

Die Kopierfunktionen kommen ohne zusätzliche Berechtigung aus. „In Terminal öffnen“ braucht dagegen Lesezugriff auf die Ordner: Der Finder gibt der Erweiterung keinen Zugriff auf die ausgewählten Objekte, und ohne Zugriff verweigert macOS, einen Ordner an eine andere App weiterzureichen. Die Erweiterung hat deshalb eine Ausnahme für Lesezugriff auf alle Dateien (siehe unten). Dieselbe Ausnahme braucht „Auf GitHub öffnen“, um die Datei `.git/config` des Repositorys zu lesen; die Webseite selbst darf jede Erweiterung öffnen.

### Dateien ändern: nur über FinderMenuHelper

Mit einer Ausnahme könnte die Erweiterung auch Schreibzugriff bekommen. Das hilft aber nicht: macOS versieht jede Datei, die ein Prozess in der Sandbox anlegt oder ändert, mit dem Attribut `com.apple.quarantine` (Wert `0086;…`). Ein Test mit einem Programm in derselben Sandbox ergab:

| Aktion des Programms in der Sandbox | Ergebnis |
|---|---|
| Datei anlegen, kopieren, umbenennen oder ihre Berechtigungen ändern (`chmod`) | Die Datei bekommt die Quarantäne |
| Datei nur lesen | Keine Änderung |
| Quarantäne entfernen (`removexattr`) | Verweigert |
| `LSFileQuarantineEnabled = NO` in der Info.plist | Wirkungslos |

Ein so markiertes Skript verweigert das Terminal mit „operation not permitted“, und eine so markierte App blockiert Gatekeeper. Ein „Ausführbar machen“ in der Erweiterung würde ein Skript also gerade unbrauchbar machen.

Die Erweiterung ändert deshalb keine Dateien. Sie behält nur Lesezugriff und übergibt Änderungen an FinderMenuHelper:

1. **Auftrag ablegen.** Die Aktion (`HelperAction`) schreibt einen Auftrag (`HelperRequest`) als Datei in den Container der Erweiterung, `~/Library/Containers/de.adcore.FinderMenu.FinderMenuExtension/Data/Library/Application Support/Requests`. Dort darf sie schreiben.
2. **Helper starten.** `HelperClient` startet `FinderMenu.app/Contents/Helpers/FinderMenuHelper.app` über `NSWorkspace`. LaunchServices startet ihn als eigenständiges Programm: Er läuft nicht in der Sandbox der Erweiterung, und seine Dateien bleiben ohne Quarantäne. Startargumente reicht macOS aus der Sandbox nicht weiter, deshalb der Weg über eine Datei.
3. **Auftrag ausführen.** Der Helper nimmt die Aufträge der Reihe nach und benennt jeden vorher um, damit ihn kein zweiter Helper ausführt. Dann führt er ihn aus und beendet sich. Aufträge, die älter als 60 Sekunden sind, verwirft er, etwa nach einem fehlgeschlagenen Start.

Das gilt auch für Skripte, die ein anderes Programm ausführen soll: „Als Administrator starten“ lässt den Helper ein `.command`-Skript schreiben und im Terminal öffnen. Aus der Erweiterung geschrieben, verweigerte das Terminal es.

Auch AppleScript schickt der Helper ab: „Neues Fenster“ lässt den Finder zwei Fenster anordnen. Beim ersten Mal fragt macOS, ob FinderMenu den Finder steuern darf, mit der Begründung aus `NSAppleEventsUsageDescription`. macOS rechnet die Apple Events des Helpers der App zu, in der er steckt: Frage, Begründung und Eintrag unter Automation gehören zu `de.adcore.FinderMenu`. Die Begründung muss deshalb in der Info.plist der **App** stehen (Build-Einstellung `INFOPLIST_KEY_NSAppleEventsUsageDescription` des Targets FinderMenu, übersetzt in `FinderMenu/InfoPlist.xcstrings`). Fehlt sie dort, lehnt macOS ohne Frage ab, und FinderMenu erscheint nie in der Liste; im Protokoll von `tccd` steht dann „No usage string found (key:NSAppleEventsUsageDescription)“. Der Helper hat denselben Text (Target FinderMenuHelper, `FinderMenuHelper/InfoPlist.xcstrings`), falls macOS ihn einmal selbst fragen lässt.. Erst nach dieser Frage steht FinderMenu unter Systemeinstellungen > Datenschutz & Sicherheit > Automation; vorher lässt es sich dort nicht hinzufügen, denn macOS trägt Apps nur ein, wenn sie zum ersten Mal eine andere App steuern wollen. Dort lässt sich die Erlaubnis später zurücknehmen oder nachträglich erteilen. Ohne sie öffnet der Helper den Ordner normal und erklärt in einem Dialog, wo man sie erteilt.

Damit die Frage nicht erst beim ersten neuen Fenster kommt, zeigt die App unter dem Status der Erweiterung, ob FinderMenu den Finder steuern darf, solange eine der beiden Funktionen von „Neues Fenster“ eingeschaltet ist. Hat macOS noch nicht gefragt, löst „Erlaubnis anfragen …“ die Frage aus; wurde sie abgelehnt, öffnet „Automation-Einstellungen öffnen …“ die passende Stelle in den Systemeinstellungen. Prüfen kann sie nur der Helper, denn die App selbst darf in der Sandbox keine Apple Events an den Finder schicken. Die App startet ihn dafür, doch Startargumente aus der Sandbox kommen nicht an. `FinderAccessExchange` (`Shared/FinderAccess.swift`) tauscht deshalb zwei Dateien im Einstellungsordner aus: Die App schreibt `FinderAccessRequest.plist` mit `asksUser` und startet den Helper; er holt die Anfrage ab, prüft mit `AEDeterminePermissionToAutomateTarget` (`FinderMenuHelper/FinderPermission.swift`), fragt nur bei `asksUser` nach und schreibt das Ergebnis in `FinderAccess.plist`. Ein Apple Event schickt er dabei nicht. Die App wartet, bis sich der Helper beendet, und liest das Ergebnis. Ohne Nachfrage prüft sie bei jedem Aktivieren erneut, denn die Erlaubnis kann sich in den Systemeinstellungen geändert haben. Anfragen, die älter als eine Minute sind, verwirft der Helper, damit ein später gestarteter Helper nicht unerwartet fragt.

Zielordner auf Netzwerkfreigaben verbindet der Helper selbst, wenn die Freigabe nicht verbunden ist: mit `NetFSMountURLSync` wie „Mit Server verbinden“ im Finder, mit dem Passwort aus dem Schlüsselbund oder einem Dialog, der danach fragt. Dafür speichert `DestinationFolder` außer dem Pfad die Adresse der Freigabe (`smb://nas.local/Austausch`) und den Pfad darin; die App liest beides beim Hinzufügen aus den Eigenschaften des Volumes (`volumeURLForRemountingKey`). So findet der Helper den Ordner auch, wenn die Freigabe unter einem anderen Namen eingehängt ist, etwa `/Volumes/Austausch-1`. Die App selbst darf die Ordner in ihrer Sandbox nicht ansehen und zeigt deshalb nur, ob sie lokal oder im Netzwerk liegen.

Der Helper hat die Rechte des angemeldeten Benutzers, nicht mehr. Aufträge ablegen kann nur, wer in den Container der Erweiterung schreiben darf: die Erweiterung selbst und Programme ohne Sandbox, die die Dateien ohnehin direkt ändern könnten.

### Falle: der Benutzerordner

In der Sandbox zeigen `FileManager.default.homeDirectoryForCurrentUser`, `NSHomeDirectory()` und `NSString.abbreviatingWithTildeInPath` nicht auf `/Users/name`. Sie zeigen auf den Container der Erweiterung, `~/Library/Containers/de.adcore.FinderMenu.FinderMenuExtension/Data`. Verwende stattdessen `HomeDirectory`:

```swift
HomeDirectory.path                    // "/Users/name"
HomeDirectory.contains(item.path)     // Liegt das Objekt im Benutzerordner?
HomeDirectory.abbreviate(item.path)   // "~/Documents/Bericht.pdf"
```

### Mehr Zugriff freischalten

Zusätzliche Rechte heißen *Temporary Exceptions* und stehen in den `.entitlements`-Dateien der Targets. Beide Dateien sind bereits eingerichtet (Build-Einstellung **Code Signing Entitlements**, `CODE_SIGN_ENTITLEMENTS`):

| Datei | Enthält |
|---|---|
| `FinderMenuExtension/FinderMenuExtension.entitlements` | Lesezugriff auf alle Dateien (`absolute-path.read-only` mit `/`), für „In Terminal öffnen“, für die Git-Konfiguration bei „Auf GitHub öffnen“ und zum Lesen der Einstellungen |
| `FinderMenu/FinderMenu.entitlements` | Schreibzugriff auf `~/Library/Application Support/de.adcore.FinderMenu/`, für die Einstellungen |

FinderMenuHelper hat keine `.entitlements`-Datei und keine Sandbox.

Braucht eine Aktion mehr, etwa Lesezugriff auf weitere Orte, ergänze den passenden Schlüssel in der Datei der Erweiterung. Schreibzugriff ist zwar ebenso möglich, wegen der Quarantäne aber nicht sinnvoll; Änderungen gehören in FinderMenuHelper.

```xml
<key>com.apple.security.temporary-exception.files.home-relative-path.read-only</key>
<array>
    <string>/Projekte/</string>
</array>
```

Xcode führt die Datei beim Bauen mit der Sandbox-Einstellung (`ENABLE_APP_SANDBOX`) zusammen; die Datei selbst wird nicht ins Bundle kopiert. Das Ergebnis prüfst du mit:

```sh
codesign -d --entitlements - <Pfad>/FinderMenu.app/Contents/PlugIns/FinderMenuExtension.appex
```

| Schlüssel `com.apple.security.temporary-exception.files.…` | Wirkung |
|---|---|
| `home-relative-path.read-only` | Lesen, Pfade relativ zum Benutzerordner |
| `home-relative-path.read-write` | Lesen und Schreiben, Pfade relativ zum Benutzerordner |
| `absolute-path.read-only` | Lesen, absolute Pfade wie `/Volumes/` |
| `absolute-path.read-write` | Lesen und Schreiben, absolute Pfade |

Zu beachten:

- Jeder Pfad beginnt mit `/`, auch relative Pfade (`/` allein steht für den ganzen Benutzerordner). Pfade zu Ordnern enden ebenfalls mit `/`, z. B. `/Projekte/`.
- Gib nur so viel frei wie nötig: lieber `read-only` als `read-write` und lieber einzelne Ordner als alles. Der Lesezugriff auf alle Dateien ist der Preis für „In Terminal öffnen“ und „Auf GitHub öffnen“, weil Ordner und Repositorys überall liegen können. Selbst liest die Erweiterung nur ihre Einstellungen und Git-Konfigurationen, keine Inhalte der ausgewählten Dateien.
- Im Mac App Store sind solche Ausnahmen nur mit Begründung möglich. Für die Verteilung über GitHub und DMG spielt das keine Rolle.
- Ohne passende Ausnahme bleibt eine Aktion, die Dateien liest, wirkungslos, weil die Sandbox den Zugriff verweigert.

Details beschreibt Apple unter [App Sandbox Temporary Exception Entitlements](https://developer.apple.com/library/archive/documentation/Miscellaneous/Reference/EntitlementKeyReference/Chapters/AppSandboxTemporaryExceptionEntitlements.html).

### Einstellungen zwischen App und Erweiterung teilen

App und Erweiterung sind getrennte Prozesse mit getrennten Sandboxes; `UserDefaults` der einen sieht die andere nicht. Der übliche Weg, *App Groups*, setzt eine Team-ID in der Signatur voraus. Die Releases werden aber ad-hoc signiert und haben keine Team-ID; macOS fragt dann bei jedem Start nach, ob die App auf die Daten anderer Apps zugreifen darf.

FinderMenu speichert seine Einstellungen deshalb selbst, in `~/Library/Application Support/de.adcore.FinderMenu/Settings.plist`:

- `Shared/SharedSettings.swift` beschreibt die Einstellungen als `Codable`-Struct und liest und schreibt die Datei (`load()`, `save()`, `update { … }`).
- Die App darf in diesen Ordner schreiben (`FinderMenu.entitlements`), die Erweiterung darf ihn lesen (Lesezugriff auf alle Dateien).
- Die Erweiterung liest die Datei bei jedem Rechtsklick neu. Änderungen in der App gelten deshalb sofort.
- Der Code in `Shared/` ist mit `nonisolated` markiert, weil die App ihren Code standardmäßig auf dem Main Actor ausführt (`SWIFT_DEFAULT_ACTOR_ISOLATION`), die Erweiterung aber nicht. So verhält er sich in beiden Targets gleich. Neue Typen in `Shared/` brauchen deshalb ebenfalls `nonisolated`.

Bisher gibt es drei Einstellungen: `terminalBundleIdentifier` (die Terminal-App), `hiddenFunctions` (siehe [Abschnitt 7](#7-funktionen-ein--und-ausschalten)) und `destinationFolders` (die Zielordner von „Kopieren nach“ und „Bewegen nach“). Eine neue Einstellung kommt in drei Schritten dazu:

1. **Eigenschaft ergänzen.** Füge sie `SharedSettings` als Optional hinzu, damit ältere Dateien ohne diesen Wert weiter gelesen werden können. `nil` steht für den Standardwert:

   ```swift
   /// Separator between several copied items; `nil` stands for a line break.
   var copySeparator: String?
   ```

2. **In der App bearbeiten.** Lies den Wert aus `store.settings` und ändere ihn mit `store.update { $0.copySeparator = … }`. Schlägt das Speichern fehl, zeigt die App eine Fehlermeldung.
3. **In der Erweiterung lesen**, wo er gebraucht wird, etwa `SharedSettings.load().copySeparator ?? "\n"`.

Zur Terminal-Einstellung: Zur Auswahl stehen die installierten Apps aus `TerminalApp.knownBundleIdentifiers` (Terminal, iTerm, Ghostty, Warp, WezTerm) und über „Andere App …“ jede beliebige App. `TerminalApp.preferred(in:)` liefert die gewählte App oder Terminal, falls keine gewählt oder die gewählte nicht mehr installiert ist. Eine Terminal-App, die öfter gebraucht wird, nimmst du mit ihrer Bundle-ID in `knownBundleIdentifiers` auf. Voraussetzung ist, dass sie einen übergebenen Ordner in einem neuen Fenster oder Tab öffnet, so wie beim Ziehen eines Ordners auf ihr Symbol im Dock.

### Sandbox-Probleme erkennen

Verweigert die Sandbox einen Zugriff, steht das im Systemprotokoll:

```sh
log stream --style compact --predicate 'eventMessage CONTAINS "FinderMenuExtension" AND eventMessage CONTAINS "deny"'
```

Eine Zeile wie `Sandbox: FinderMenuExtension(1234) deny(1) file-read-data /Users/name/…` zeigt, welcher Zugriff fehlte.

---

## 9. Übersetzung

Die Texte stehen auf **Englisch** im Code, Deutsch ist die Übersetzung. Es gibt fünf String-Kataloge:

| Katalog | Inhalt | Im Code |
|---|---|---|
| `FinderMenuExtension/Localizable.xcstrings` | Menütitel der Aktionen | `String(localized: "Copy Path", comment: "…")` |
| `Shared/Shared.xcstrings` | Namen und Beispiele der Funktionen, Titel der Untermenüs | `LocalizedStringResource("…", table: "Shared", comment: "…")` |
| `FinderMenu/Localizable.xcstrings` | Texte der App | `Text("…")`, `String(localized: "…")` |
| `FinderMenuHelper/Localizable.xcstrings` | Dialoge, Fehlermeldungen und Dateinamen des Helpers | `String(localized: "…", comment: "…")` |
| `FinderMenu/InfoPlist.xcstrings` | Werte aus der Info.plist der App, z. B. `NSAppleEventsUsageDescription` für die Frage nach der Finder-Steuerung | Build-Einstellung `INFOPLIST_KEY_…` |
| `FinderMenuHelper/InfoPlist.xcstrings` | Werte aus der Info.plist des Helpers, dieselbe Begründung | Build-Einstellung `INFOPLIST_KEY_…` |

- **Texte in `Shared/`** brauchen immer `table: "Shared"`. Ohne diese Angabe landen sie in den `Localizable`-Katalogen aller drei Targets und müssten mehrfach übersetzt werden.
- **Kommentare:** Der Kommentar erscheint im Katalog und erklärt beim Übersetzen, wo der Text steht.
- **Platzhalter:** Sie werden zu Formatangaben, `\(count)` (Int) zu `%lld` und `\(fileExtension)` (String) zu `%@`. In der Übersetzung darf der Platzhalter an anderer Stelle stehen: aus „Copy %lld Paths“ wird „%lld Pfade kopieren“.
- **Katalog pflegen:** Nach einem Build in Xcode stehen neue Texte automatisch im passenden Katalog. Übersetze sie dort; fehlt eine Übersetzung, erscheint der englische Text.
- **Ein- und Mehrzahl:** Statt getrennter Texte kann ein Text im Katalog auch nach Anzahl variieren (*Vary by Plural*). Die vorhandenen Aktionen verwenden getrennte Texte; beides funktioniert.
- **Typografie:** Deutsche Texte verwenden „…“ als Anführungszeichen und … als Auslassungszeichen.
- **Sprache der Erweiterung:** Die Erweiterung erscheint in der Sprache, die in macOS eingestellt ist.

Mehr zu String-Katalogen: [Localizing and varying text with a string catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog).

---

## 10. Testen und Fehlersuche

### 10.1 Automatische Tests

Das Target **FinderMenuTests** prüft die Funktionen ohne Finder, mit [Swift Testing](https://developer.apple.com/documentation/testing): Verfügbarkeit, Titel und Texte der Aktionen, den Aufbau des Menüs samt Tags, die Einstellungen und alles, was der Helper an Dateien ändert.

- **Starten:** Schema **FinderMenu** wählen und ⌘U drücken. Einzelne Tests startest du mit der Raute neben `@Test` oder im Test-Navigator (⌘6). Im Terminal, im Projektordner: `xcodebuild test -scheme FinderMenu -destination 'platform=macOS'`.
- **Intel:** Auf einem Mac mit Apple Silicon laufen die Tests mit `xcodebuild test -scheme FinderMenu -destination 'platform=macOS,arch=x86_64'` auch als Intel-Code, unter Rosetta (siehe [Systemvoraussetzungen](#systemvoraussetzungen)).
- **Aufbau:** Die Tests laufen ohne Host-App und ohne Sandbox. FinderMenuTests kompiliert dafür den Code aus `Shared/`, `FinderMenuExtension/` und `FinderMenuHelper/` selbst mit; ein `@testable import` ist nicht nötig. Ausgenommen sind der Einstiegspunkt des Helpers, die `Info.plist` der Erweiterung und die String-Kataloge (`membership-exceptions` in `project.xcproj`). Neue Dateien in diesen Ordnern gehören automatisch dazu.
- **Schema:** Xcode nimmt Tests ohne Host-App nicht von selbst in das Schema der App auf. Das geteilte Schema `FinderMenu.xcodeproj/xcshareddata/xcschemes/FinderMenu.xcscheme` enthält sie deshalb ausdrücklich.
- **Echtes Dateisystem:** Jeder Test arbeitet in einem eigenen temporären Ordner, der danach gelöscht wird. Ein Skript, das der Helper ausführbar macht, läuft im Test also wirklich. Die Einstellungen der App lesen die Tests nur, etwa für die Zielordner unter „Kopieren nach“.
- **Englische Texte:** Die String-Kataloge gehören nicht zum Test-Target. Die Tests vergleichen deshalb die englischen Texte aus dem Code, unabhängig von der Sprache von macOS.
- **Nicht abgedeckt:** das Kontextmenü im Finder selbst, das Öffnen der Terminal-App, das Anordnen der Fenster (die AppleScripts werden nur gegen das Wörterbuch des Finders übersetzt, nicht ausgeführt), die Frage von macOS nach der Finder-Erlaubnis (die Tests prüfen sie nur, ohne zu fragen), echte Netzwerkfreigaben und die Oberfläche der App. Das prüfst du im Finder, siehe [Abschnitt 10.3](#103-im-finder-testen).

Ein Test für „Datei-URL kopieren“ aus [Abschnitt 2](#2-schnellstart-eine-neue-funktion-in-sechs-schritten) gehört in `FinderMenuTests/CopyActionTests.swift`:

```swift
@Test("Copy File URL")
func copyFileURL() {
    let action = CopyFileURLAction()
    #expect(action.title(for: select(items.pdf)) == "Copy File URL")
    #expect(action.title(for: select(items.pdf, items.folder)) == "Copy 2 File URLs")
    #expect(action.text(for: select(items.pdf)) == items.pdf.absoluteString)
}
```

- **`items`** sind die Beispieldateien der Testgruppe (`SampleItems`); **`select(_:)`** macht daraus eine Auswahl wie im Finder.
- **Menüreihenfolge:** Einige Tests in `MenuTests.swift` zählen alle Funktionen in Menüreihenfolge auf, mit Aktion und Namen, und vergleichen ganze Menüs. Sie schlagen fehl, bis du die neue Funktion dort ergänzt. Das ist gewollt: So fällt jede Änderung am Menü auf.
- **Funktionen, die Dateien ändern:** `HelperOperations.run(_:)` mit einem `HelperRequest` aufrufen und das Ergebnis im temporären Ordner prüfen, wie in `SymbolicLinkTests.swift`.
- **Dateirechte:** Tests, die die Rechte neu angelegter Dateien prüfen, gehören in `FilePermissionTests`. Diese Tests laufen nacheinander, weil „Ausführbar machen“ kurz die umask verstellt.

### 10.2 Ohne Finder ausprobieren

Für einen schnellen Blick ohne Test genügt ein kleines Skript. Titel, Verfügbarkeit und kopierte Texte lassen sich so ohne Finder prüfen: Die Aktionen sind normales Swift, und `CopyAction` trennt den Text vom Kopieren. Im Terminal, im Projektordner:

```sh
TRY=$(mktemp -d)
cat > "$TRY/main.swift" <<'EOF'
import Foundation

let selection = FinderSelection(urls: [
    URL(filePath: "/Users/name/Documents/Bericht.pdf"),
    URL(filePath: "/Users/name/Documents/Projekt/"),
])
for function in MenuLayout.functions where function.action.isAvailable(for: selection) {
    print("▸", function.action.title(for: selection))
    if let copyAction = function.action as? any CopyAction {
        print(copyAction.text(for: selection))
    }
}
EOF
swiftc -o "$TRY/try" "$TRY/main.swift" FinderMenuExtension/*.swift FinderMenuExtension/Actions/*.swift Shared/*.swift && "$TRY/try"
```

Ausgabe:

```text
▸ Copy 2 Paths
/Users/name/Documents/Bericht.pdf
/Users/name/Documents/Projekt
▸ Copy 2 Names
Bericht.pdf
Projekt
▸ Copy 2 Paths for Terminal
/Users/name/Documents/Bericht.pdf /Users/name/Documents/Projekt
▸ Copy 2 Markdown Links
[Bericht.pdf](file:///Users/name/Documents/Bericht.pdf)
[Projekt](file:///Users/name/Documents/Projekt/)
```

- **Die Pfade müssen nicht existieren.** Ein `/` am Ende steht für einen Ordner, der Typ ergibt sich aus der Endung.
- **Die Titel erscheinen auf Englisch**, weil der Test die String-Kataloge nicht einbindet.
- **„Pfad mit ~“ fehlt**, weil `/Users/name` nicht dein Benutzerordner ist.
- **Ausgeschaltete Funktionen erscheinen trotzdem**, weil der Test die Einstellungen nicht auswertet; das übernimmt im Finder `MenuBuilder`.
- **Die Zwischenablage bleibt unberührt.**

### 10.3 Im Finder testen

1. Schema **FinderMenu** wählen und starten (⌘R).
2. Im Fenster der App prüfen, ob die Erweiterung eingeschaltet ist; sonst über „Erweiterungseinstellungen öffnen …“ einschalten.
3. Nach jeder Änderung am Code neu starten (⌘R) und anschließend den Finder neu starten, damit er die neue Version der Erweiterung lädt: `killall Finder`, oder im Dock mit gedrückter ⌥-Taste rechts auf den Finder klicken und „Neu starten“ wählen. Änderungen an den Einstellungen in der App brauchen keinen Neustart.
4. Verschiedene Fälle durchspielen: eine Datei, mehrere Dateien, ein Ordner, eine App, Dateien und Ordner gemischt, der Fensterhintergrund, ein Eintrag der Seitenleiste und eine Datei auf einem externen Volume.
5. Die neue Funktion in der App aus- und wieder einschalten und prüfen, dass sie im Menü verschwindet und wiederkommt.
6. „In Terminal öffnen“ mit jeder Terminal-App prüfen, die in der App zur Wahl steht. Beim ersten Ordner in Schreibtisch, Dokumente oder Downloads fragt macOS die Terminal-App eventuell einmal, ob sie darauf zugreifen darf.
7. „Auf GitHub öffnen“ in einem Repository mit Remote auf github.com prüfen: am Ordner des Repositorys, an einer Datei in einem Unterordner und am Fensterhintergrund. In einem Repository ohne GitHub-Remote und außerhalb von Repositorys darf der Eintrag nicht erscheinen. Liegt das Repository in Schreibtisch, Dokumente oder Downloads, kann macOS beim ersten Rechtsklick fragen, ob FinderMenu auf den Ordner zugreifen darf; ohne Erlaubnis fehlt der Eintrag dort.
8. „Symbolischen Link erstellen“ an einer Datei, einem Ordner und mehreren Objekten prüfen: Der Link erscheint neben dem Original, ist ausgewählt und öffnet das Original. Beim Fensterhintergrund und in der Seitenleiste darf der Eintrag nicht erscheinen.
9. „Berechtigungen“ prüfen: Bei einem Skript erscheint „Ausführbar machen“, danach läuft es im Terminal (`./skript.sh`), und das Menü bietet „Nicht mehr ausführbar“ an. Bei Ordnern fehlen beide. Die Kreise zeigen den aktuellen Stand (vergleiche mit `ls -l` oder dem Informationsfenster des Finders). Bei Dateien anderer Benutzer, etwa in `/Applications`, fehlt das Untermenü.
10. „Neue Datei“ im Fensterhintergrund und an einem markierten Ordner prüfen: Der Dialog kommt nach vorn und schlägt „Ohne Titel.txt“ vor, der Name ohne Endung ist markiert. Die neue Datei ist danach ausgewählt; ein Shell-Skript läuft sofort (`./Ohne\ Titel.sh`). Ein vergebener Name meldet einen Fehler, statt die Datei zu überschreiben. Bei Dateien und in `/System` fehlt das Untermenü.
11. „Als Administrator starten“ an einer App (etwa TextEdit) und an einem ausführbaren Skript prüfen: Die eingestellte Terminal-App öffnet sich, zeigt den Befehl und fragt nach dem Passwort. Bei Dokumenten, Ordnern und nicht ausführbaren Skripten fehlt der Eintrag.
12. „Neues Fenster“ in einem Finder-Fenster prüfen: Beim ersten Mal fragt macOS, ob FinderMenu den Finder steuern darf. Vorher steht FinderMenu nicht in der Liste unter Datenschutz & Sicherheit > Automation und lässt sich dort auch nicht hinzufügen. Die Frage lässt sich auch vorab in der App mit „Erlaubnis anfragen …“ auslösen; danach zeigt die App „FinderMenu darf Finder-Fenster anordnen.“, nach einer Ablehnung den Knopf „Automation-Einstellungen öffnen …“. Danach liegt das neue Fenster in derselben Größe direkt rechts neben dem aktuellen oder darunter. Reicht der Platz bis zum Bildschirmrand, zur Menüleiste oder zum Dock nicht, rücken beide Fenster gerade so weit, dass sie hineinpassen. Passen zwei Fenster dieser Größe gar nicht nebeneinander bzw. übereinander, bekommt jedes die halbe Breite bzw. Höhe des Bildschirms. Auf einem zweiten Bildschirm gilt dessen Fläche. Ist kein Finder-Fenster offen, etwa bei einem Ordner auf dem Schreibtisch, öffnet der Finder den Ordner wie gewohnt; sonst richtet sich das neue Fenster nach dem vordersten. Lehnst du die Frage ab, öffnet sich der Ordner normal, und ein Dialog erklärt, wo die Erlaubnis zu erteilen ist.
13. „Kopieren nach“ prüfen: In der App Zielordner hinzufügen, darunter einen auf einer Netzwerkfreigabe. Im Finder erscheinen sie unter „Kopieren nach“. Eine Datei zweimal kopieren ergibt „Bericht 2.pdf“; einen Ordner in sich selbst zu kopieren meldet einen Fehler. Bei getrennter Freigabe verbindet FinderMenu sie zuerst. Dauert das Kopieren länger als eine halbe Sekunde, zeigt ein Fenster den Fortschritt, und „Abbrechen“ stoppt nach dem aktuellen Objekt. „Ziele bearbeiten …“ öffnet die App.
14. „Bewegen nach“ prüfen: Das Original verschwindet und liegt danach im Zielordner, ein belegter Name bekommt eine Nummer. Ein Objekt, das schon im Zielordner liegt, bleibt unverändert. Bei Objekten in `/System` oder `/etc` fehlt der Eintrag, weil sie ihren Ordner nicht verlassen dürfen. Zwischen zwei Volumes kopiert FinderMenu erst vollständig und löscht dann das Original. Rückgängig machen (⌘Z) im Finder gibt es dafür nicht.

### 10.4 Protokoll lesen

Die Erweiterung schreibt ins Systemprotokoll, wenn sie startet und wenn sie eine Funktion ausführt:

```sh
log stream --level info --predicate 'subsystem == "de.adcore.FinderMenu"'
```

```text
… Extension launched from /Users/name/Library/Developer/Xcode/DerivedData/…/FinderMenuExtension.appex
… Running copyPath for 1 item(s)
```

FinderMenuHelper schreibt unter demselben Subsystem mit der Kategorie `Helper`, welche Aufträge er ausführt und woran sie scheitern. Verworfene Aufträge meldet `HelperRequestQueue`, Startprobleme `HelperClient`.

Eigene Meldungen schreibst du mit einem `Logger`:

```swift
import os

private let logger = Logger(subsystem: "de.adcore.FinderMenu", category: "CopyFileURLAction")

logger.error("Could not read \(item.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
```

Variable Werte erscheinen im Protokoll als `<private>`, solange sie nicht mit `privacy: .public` markiert sind. Markiere nur Werte so, die jeder lesen darf.

### 10.5 Debugger

Nach dem ersten Rechtsklick läuft der Prozess `FinderMenuExtension`. In Xcode hängst du dich mit **Debug ▸ Attach to Process by PID or Name…** und dem Namen `FinderMenuExtension` an ihn an. Danach halten Breakpoints in `menu(for:)`, `isAvailable(for:)` oder `perform(on:)` an.

### 10.6 Registrierung prüfen

Jede Kopie der App meldet ihre Erweiterung bei macOS an: beim ersten Start, aber auch schon beim Bauen, denn Xcode und `xcodebuild` registrieren jede gebaute App bei LaunchServices (Build-Schritt *RegisterWithLaunchServices*), auch FinderMenuHelper. Welche Kopie aktiv ist, zeigt:

```sh
pluginkit -m -v -i de.adcore.FinderMenu.FinderMenuExtension
```

Ein `+` am Zeilenanfang heißt eingeschaltet, ein `-` ausgeschaltet; am Ende steht der Pfad der verwendeten Kopie. Alle angemeldeten Kopien listet:

```sh
pluginkit -mADv -i de.adcore.FinderMenu.FinderMenuExtension
```

Liegen mehrere herum, etwa aus verschiedenen DerivedData-Ordnern, aus einem Release-Build oder in `/Applications`, melde die überflüssigen ab und lösche sie anschließend:

```sh
pluginkit -r <Pfad>/FinderMenu.app/Contents/PlugIns/FinderMenuExtension.appex
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u <Pfad>/FinderMenu.app/Contents/Helpers/FinderMenuHelper.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u <Pfad>/FinderMenu.app
```

Beim Bauen entsteht FinderMenuHelper.app außerdem einzeln neben FinderMenu.app im Produktordner; melde auch diese Kopie ab.

### 10.7 Häufige Probleme

| Problem | Ursache und Lösung |
|---|---|
| Keine FinderMenu-Einträge im Kontextmenü | Die Erweiterung ist ausgeschaltet, oder alle Funktionen sind in der App ausgeschaltet. In der App prüfen, danach den Finder neu starten. |
| macOS 15.0 oder 15.1: kein Schalter für die Erweiterung | Diesen beiden Versionen fehlt in den Systemeinstellungen die Liste der Finder-Erweiterungen; Apple hat sie mit macOS 15.2 nachgereicht. Am besten aktualisieren, sonst im Terminal einschalten: `pluginkit -e use -i de.adcore.FinderMenu.FinderMenuExtension`, danach den Finder neu starten. |
| App lässt sich nicht öffnen, macOS meldet, sie sei mit dieser macOS-Version nicht kompatibel | Der Mac hat eine ältere Version als macOS 14 ([Systemvoraussetzungen](#systemvoraussetzungen)). |
| Neue Funktion fehlt | Nicht in `MenuLayout.entries` eingetragen, in der App ausgeschaltet, `isAvailable(for:)` liefert `false`, oder der Finder verwendet noch die alte Version. Finder neu starten und mit `pluginkit` prüfen, welche Kopie aktiv ist. |
| „Switch must be exhaustive“ beim Bauen | Ein Fall von `MenuFunction` fehlt in `name`, `symbolName`, `example` oder in `MenuFunction+Action.swift`. |
| Untermenü fehlt | Keine Funktion darin ist für die Auswahl verfügbar oder eingeschaltet. |
| Eintrag ohne Symbol | `symbolName` ist falsch geschrieben, oder das Symbol gibt es auf dieser macOS-Version nicht. |
| Funktion tut nichts | Protokoll prüfen ([Abschnitt 10.4](#104-protokoll-lesen)); häufig verweigert die Sandbox den Zugriff ([Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)). |
| Text erscheint auf Englisch | Die Übersetzung fehlt im richtigen Katalog (siehe [Abschnitt 9](#9-übersetzung)). |
| „In Terminal öffnen“ tut nichts | Im Protokoll steht dann „Could not open … folder(s) with …“. Meist fehlt der Lesezugriff: Entitlements der Erweiterung mit `codesign` prüfen ([Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)). Öffnet die App das Fenster, aber nicht im Ordner, unterstützt sie keine übergebenen Ordner; dann eine andere Terminal-App wählen. |
| Funktion, die Dateien ändert, tut nichts | Im Protokoll nach „Could not start FinderMenuHelper“ oder „Dropped the outdated request“ suchen ([Abschnitt 10.4](#104-protokoll-lesen)). Fehlt `FinderMenu.app/Contents/Helpers/FinderMenuHelper.app`, ist das Target FinderMenuHelper nicht eingebettet (Kopierphase „Embed Helper“ des Targets FinderMenu). |
| „Als Administrator starten“ öffnet kein Terminal | Im Protokoll (Kategorie `Helper`) steht der Grund. Die eingestellte Terminal-App muss `.command`-Skripte öffnen können (Terminal, iTerm, WezTerm); sonst nimmt der Helper Terminal. |
| „Neues Fenster“ ordnet nichts an | FinderMenu darf den Finder nicht steuern: unter Systemeinstellungen > Datenschutz & Sicherheit > Automation bei FinderMenu den Finder einschalten. Die App zeigt den Stand an und öffnet die Stelle mit „Automation-Einstellungen öffnen …“. |
| FinderMenu fehlt unter Datenschutz & Sicherheit > Automation | macOS trägt eine App erst ein, wenn sie zum ersten Mal eine andere App steuern will; von Hand hinzufügen lässt sie sich dort nicht. In der App „Erlaubnis anfragen …“ anklicken oder „Neues Fenster“ einmal ausführen und bei der Frage „Erlauben“ wählen. Kommt keine Frage, die Entscheidung mit `tccutil reset AppleEvents de.adcore.FinderMenu` zurücksetzen und es erneut versuchen. |
| Keine Frage, „Neues Fenster“ meldet sofort „darf den Finder nicht steuern“ | Der App fehlt `NSAppleEventsUsageDescription` in ihrer Info.plist; dann lehnt macOS still ab. Im Protokoll steht „No usage string found“: `/usr/bin/log show --last 10m --predicate 'process == "tccd"' \| grep -i usage`. Die Begründung gehört ins Target FinderMenu, nicht nur in den Helper (siehe [Abschnitt 8](#8-was-in-der-sandbox-möglich-ist)). |
| „Kopieren nach“ oder „Bewegen nach“ meldet einen fehlenden Ordner | Der Zielordner wurde umbenannt, verschoben oder gelöscht. In der App entfernen und neu hinzufügen. Bei Netzwerkfreigaben nennt die Meldung den Server, wenn die Verbindung scheitert. |
| „Auf GitHub öffnen“ fehlt | Das Repository hat keinen Remote auf github.com (prüfen mit `git remote -v`), der Remote verwendet einen SSH-Alias aus `~/.ssh/config` oder einen GitHub-Enterprise-Server, oder ein Objekt der Auswahl liegt außerhalb des Repositorys (siehe [Abschnitt 12](#wie-auf-github-öffnen-das-repository-findet)). |
| Einstellung wird nicht übernommen | Zeigt die App beim Ändern einen Fehler, fehlt ihr Schreibzugriff auf den Einstellungsordner. Sonst prüfen, was in `~/Library/Application Support/de.adcore.FinderMenu/Settings.plist` steht. |
| Test meldet „Cannot find … in scope“ | Der Code liegt außerhalb von `Shared/`, `FinderMenuExtension/` und `FinderMenuHelper/`, etwa in `FinderMenu/` (der App, die nicht zum Test-Target gehört), oder die Datei ist in `project.xcproj` für FinderMenuTests ausgenommen. |
| ⌘U meldet, das Schema sei nicht zum Testen eingerichtet | Das geteilte Schema `FinderMenu.xcodeproj/xcshareddata/xcschemes/FinderMenu.xcscheme` fehlt oder enthält FinderMenuTests nicht mehr ([Abschnitt 10.1](#101-automatische-tests)). |
| Menü zeigt einen alten Stand | Eine andere Kopie der App ist angemeldet ([Abschnitt 10.6](#106-registrierung-prüfen)). |

---

## 11. Checkliste für neue Funktionen

- [ ] Fall in `Shared/MenuFunction.swift` mit `name`, `symbolName` und `example`; Texte mit `table: "Shared"`
- [ ] Aktion in `FinderMenuExtension/Actions/`: ein `struct`, das `CopyAction` (Text kopieren), `HelperAction` (Dateien ändern) oder `FinderAction` (alles andere) erfüllt
- [ ] Ändert die Funktion Dateien: ein `case` in `FinderMenuHelper/HelperOperations.swift` führt die Änderung aus, Texte in `FinderMenuHelper/Localizable.xcstrings`
- [ ] Alle verwendeten Module importiert (`Foundation`, `AppKit`, `UniformTypeIdentifiers` …)
- [ ] `isAvailable(for:)` beschränkt die Funktion auf passende Auswahlen und bleibt schnell
- [ ] `title(for:)` mit Ein- und Mehrzahl, englischem Text und Kommentar
- [ ] Zuordnung in `FinderMenuExtension/MenuFunction+Action.swift`
- [ ] Platz in `Shared/MenuLayout.swift`
- [ ] Deutsche Übersetzungen in `Shared/Shared.xcstrings` und `FinderMenuExtension/Localizable.xcstrings`
- [ ] `symbolName` existiert schon unter macOS 14 (App SF Symbols, [Systemvoraussetzungen](#systemvoraussetzungen)); neuere APIs mit `#available` abgesichert
- [ ] Keine Dateiinhalte nötig, oder Sandbox-Ausnahme ergänzt ([Abschnitt 8](#8-was-in-der-sandbox-möglich-ist))
- [ ] Braucht die Funktion eine Einstellung: `SharedSettings` erweitert und in der App bearbeitbar ([Einstellungen teilen](#einstellungen-zwischen-app-und-erweiterung-teilen))
- [ ] Tests in `FinderMenuTests/` ergänzt, Aufzählungen in `MenuTests.swift` angepasst, alle Tests grün (⌘U, [Abschnitt 10.1](#101-automatische-tests))
- [ ] Im Finder ausprobiert: Datei, mehrere Objekte, Ordner, App, Fensterhintergrund, Seitenleiste; in der App aus- und eingeschaltet

---

## 12. Die vorhandenen Funktionen

| Funktion | Fall in `MenuFunction` | Aktion in `Actions/` | Angeboten für | Ergebnis |
|---|---|---|---|---|
| In Terminal öffnen | `openInTerminal` | `OpenInTerminalAction.swift` | nur Ordner, auch beim Klick auf den Fensterhintergrund oder die Seitenleiste; auch mehrere | Öffnet jeden Ordner in einem neuen Fenster der eingestellten Terminal-App (Standard: Terminal) |
| Auf GitHub öffnen | `openOnGitHub` | `OpenOnGitHubAction.swift` | alles in einem Git-Repository mit Remote auf github.com, auch beim Klick auf den Fensterhintergrund; auch mehrere | Öffnet die Seite des Repositorys im Standardbrowser, z. B. `https://github.com/name/Projekt`; Objekte aus mehreren Repositorys öffnen je eine Seite |
| Neues Fenster: Nebeneinander, Übereinander | `openWindowSideBySide`, `openWindowStacked` | `NewWindowAction.swift`; angeordnet von FinderMenuHelper per AppleScript | genau ein Ordner, auch Fensterhintergrund (der Ordner erscheint dann zweimal) und Seitenleiste | Teilt die nutzbare Fläche des Bildschirms mit dem vorderen Finder-Fenster in zwei Hälften: das vordere Fenster links bzw. oben, das neue mit dem Ordner rechts bzw. unten |
| Als Administrator starten | `launchAsAdministrator` | `LaunchAsAdministratorAction.swift`; gestartet von FinderMenuHelper | genau eine App oder ausführbare Datei, nicht der Fensterhintergrund | Öffnet in der eingestellten Terminal-App ein Skript, das in den Ordner wechselt und `sudo -- <Programm>` ausführt; bei Apps das Programm im Paket, z. B. `TextEdit.app/Contents/MacOS/TextEdit`. Das Terminal fragt nach dem Passwort; schließt du es, endet auch das Programm |
| Neue Datei: Textdatei, Markdown-Datei, Shell-Skript, Leere Datei | `newTextFile`, `newMarkdownFile`, `newShellScript`, `newEmptyFile` | `NewFileAction.swift`; angelegt von FinderMenuHelper | genau ein Ordner, in den der Benutzer schreiben darf, auch Fensterhintergrund und Seitenleiste | Fragt nach dem Namen (Vorschlag „Ohne Titel.txt“), legt die Datei leer an, wählt sie im Finder aus; das Shell-Skript beginnt mit `#!/bin/zsh` und ist ausführbar |
| Symbolischen Link erstellen | `makeSymbolicLink` | `MakeSymbolicLinkAction.swift`; erstellt von FinderMenuHelper | markierte Objekte, nicht Fensterhintergrund oder Seitenleiste; nicht auf schreibgeschützten Volumes; auch mehrere | Legt neben jedem Objekt einen Link an, der es über seinen Namen findet, z. B. `Bericht.pdf Symlink` → `Bericht.pdf`, und wählt ihn im Finder aus |
| Kopieren nach | `copyToFolder` | `TransferAction.swift`; kopiert von FinderMenuHelper | markierte Objekte, nicht Fensterhintergrund oder Seitenleiste; auch mehrere | Ein Eintrag pro Zielordner aus der App, dazu „Ziele bearbeiten …“. Kopiert ohne zu überschreiben: belegte Namen bekommen eine Nummer wie bei „Beide behalten“ im Finder. Verbindet Netzwerkfreigaben bei Bedarf, zeigt bei längerem Kopieren den Fortschritt und lässt sich abbrechen |
| Bewegen nach | `moveToFolder` | `TransferAction.swift`; bewegt von FinderMenuHelper | wie „Kopieren nach“; zusätzlich müssen die Objekte ihren Ordner verlassen dürfen | Dieselben Zielordner wie „Kopieren nach“. Bewegt ohne zu überschreiben; Objekte, die schon im Zielordner liegen, bleiben, wo sie sind. Zwischen Volumes erst kopieren, dann das Original löschen. Kein Rückgängig im Finder |
| Ausführbar machen (chmod +x) | `makeExecutable` | `PermissionAction.swift` (`ExecutableAction`); geändert von FinderMenuHelper | eigene Dateien auf beschreibbaren Volumes, nicht Ordner oder Pakete; nur wenn der Eigentümer eine davon noch nicht ausführen darf | Wie `chmod +x`: Ausführrecht für alle, außer was die umask ausschließt |
| Nicht mehr ausführbar (chmod -x) | `removeExecutable` | ebenso | wie oben; nur wenn eine der Dateien ausführbar ist | Wie `chmod -x` |
| Eigentümer, Gruppe, Alle anderen: Lesen & Schreiben, Nur Lesen, Keine Rechte | `ownerReadWrite` … `everyoneNoAccess` (9 Fälle) | `PermissionAction.swift`; geändert von FinderMenuHelper | eigene Dateien und Ordner auf beschreibbaren Volumes, auch Fensterhintergrund und mehrere | Setzt Lesen/Schreiben der Klasse wie das Informationsfenster des Finders; Ordner bekommen mit dem Lesen auch das Öffnen (`x`), Dateien behalten ihr Ausführrecht, außer bei „Keine Rechte“ |
| Pfad kopieren | `copyPath` | `CopyPathAction.swift` | alles | `/Users/name/Documents/Bericht.pdf` |
| Dateinamen kopieren | `copyName` | `CopyNameAction.swift` | alles; bei Ordnern „Ordnernamen kopieren“ | `Bericht.pdf` |
| Dateinamen ohne Suffix kopieren | `copyNameWithoutExtension` | `CopyNameWithoutExtensionAction.swift` | nur Dateien, mindestens eine davon mit Suffix | `Bericht` |
| Pfad mit ~ kopieren | `copyHomeRelativePath` | `CopyHomeRelativePathAction.swift` | Objekte im Benutzerordner | `~/Documents/Bericht.pdf` |
| Pfad für Terminal kopieren | `copyTerminalPath` | `CopyTerminalPathAction.swift` | alles | `'/Users/name/Meine Dateien/Bericht.pdf'` |
| „cd“-Befehl kopieren | `copyChangeDirectoryCommand` | `CopyChangeDirectoryCommandAction.swift` | genau ein Ordner, auch beim Klick auf den Fensterhintergrund | `cd '/Users/name/Meine Dateien'` |
| Markdown-Link kopieren | `copyMarkdownLink` | `CopyMarkdownLinkAction.swift` | alles; nur Bilder: „Markdown-Bild kopieren“ | `[Bericht.pdf](file:///Users/name/Documents/Bericht.pdf)` |

- **Mehrere Objekte:** Jedes Objekt kommt in eine eigene Zeile.
- **Ausnahme Terminal:** Bei „Pfad für Terminal kopieren“ stehen die Pfade durch Leerzeichen getrennt in einer Zeile, sodass sie zusammen als Argumente eines Befehls eingefügt werden können.
- **Anführungszeichen:** Pfade mit Leerzeichen, Umlauten oder Sonderzeichen setzt `Shell.quote(_:)` in einfache Anführungszeichen; ein `'` im Namen wird dabei sicher maskiert. Pfade ohne solche Zeichen bleiben unverändert.

### Wie „Auf GitHub öffnen“ das Repository findet

`GitHubRepository` in `FinderMenuExtension/GitHubRepository.swift` liest nur, was Git selbst in der Arbeitskopie ablegt:

1. **Arbeitskopie finden.** Wie Git sucht die Erweiterung `.git` im ausgewählten Objekt und dann in jedem Ordner darüber; die erste Fundstelle gilt. Ein Repository ohne GitHub-Remote innerhalb eines anderen verdeckt deshalb das äußere, genau wie bei Git.
2. **Konfiguration lesen.** Meist ist `.git` ein Ordner mit der Datei `config`. In verknüpften Worktrees und in Submodulen ist `.git` eine Datei, die mit `gitdir: …` auf den eigentlichen Git-Ordner verweist. Bei Worktrees steht die Konfiguration im Haupt-Repository (`commondir`).
3. **Remote wählen.** Von den Abschnitten `[remote "…"]` zählen nur die, deren `url` auf github.com zeigt. Gibt es mehrere, gewinnt `origin`, sonst der erste.
4. **Adresse bilden.** Aus `git@github.com:name/Projekt.git`, `https://github.com/name/Projekt.git`, `ssh://git@github.com:22/name/Projekt` oder `git://github.com/name/Projekt` wird `https://github.com/name/Projekt`. Benutzernamen, Passwörter, Ports und `.git` fallen weg.

Nicht erkannt werden GitHub-Enterprise-Server, SSH-Aliase aus `~/.ssh/config` (etwa `git@github-work:name/Projekt.git`) sowie `insteadOf`-Regeln und `include`-Dateien der Git-Konfiguration.

Die Prüfung läuft bei jedem Rechtsklick. Sie liest nur die Git-Konfiguration (gewöhnliche Dateien bis 1 MB), keine Inhalte der ausgewählten Dateien. Objekte im selben Ordner teilen sich die Suche (`GitWorkingCopy.Lookup`); 2000 ausgewählte Dateien kosten so etwa 25 ms.

Weiterführend: [Finder Sync](https://developer.apple.com/documentation/findersync) in Apples Entwicklerdokumentation.
