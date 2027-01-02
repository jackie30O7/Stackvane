# Stackvane-Bedienungsanleitung

*[All languages · 所有語言](README.md)*

## Installation

1. Lade `Stackvane.dmg` unter [Releases](https://github.com/jackie30O7/Stackvane/releases/latest) herunter, öffne es und ziehe **Stackvane** auf die Verknüpfung „Programme“.
2. Stackvane ist nicht von Apple notariell beglaubigt (selbst signiert), daher blockiert macOS es beim ersten Mal. Öffne es einmal und klicke dann unter **Systemeinstellungen → Datenschutz & Sicherheit** auf **Trotzdem öffnen**.
3. In der Bildschirmmitte öffnet sich der Berechtigungsassistent. Arbeite ihn von oben nach unten durch.

Stackvane wohnt in der Menüleiste. Es listet alle Apps und Pakete auf deinem Mac mit Quelle, Version und Anbieter auf, sucht nach Updates und installiert sie für dich.

## Das Licht in der Menüleiste
- **Grün**: Alles ist aktuell. **Rot**: Updates sind verfügbar. **Cyan**: Es wird aktualisiert. **Hohl**: Wird geprüft oder wurde noch nicht geprüft.
- Klicke auf das Licht, um das Fenster in der Menüleiste zu öffnen.

## Das Menüleisten-Fenster
- Zeigt alles, wofür es ein Update gibt. Tippe einfach, um zu suchen.
- **↑ ↓** wählen ein Objekt aus, **Return** oder **Doppelklick** aktualisiert es, **Rechtsklick** zeigt weitere Aktionen, **⌘F** springt ins Suchfeld.
- **Esc** hebt die Auswahl auf; erneut gedrückt schließt es das Fenster.
- Hier gestartete Updates zeigen ihren Fortschritt direkt im Fenster, ohne das Hauptfenster zu öffnen.

## Das Hauptfenster
- Die Seitenleiste filtert nach Gruppe oder Quelle. Die Karten oben (Updates, große Updates usw.) lassen sich anklicken und zeigen ihre Objekte.
- **⌘F**, **↑ ↓**, **Return**, **Doppelklick** und **Rechtsklick** funktionieren wie im Menüleisten-Fenster. **Esc** hebt die Auswahl auf, danach die Suche.
- Mit **⌘-Klick** oder **⇧-Klick** wählst du mehrere Objekte aus; **Return** oder die Taste oben rechts aktualisiert dann nur diese.
- **Nicht aktualisierbar** listet Objekte, die Stackvane nicht aktualisieren kann. Der Grund steht in der Spalte **Status**.
- Klicke auf eine Spaltenüberschrift (**Name**, **Quelle**, **Version** oder **Status**), um danach zu sortieren. Ein weiterer Klick kehrt die Reihenfolge um.
- **Liste exportieren …** im Menü **Sortieren und filtern** sichert die angezeigte Liste als CSV-Datei für Numbers oder Excel.

## Aktualisieren
- Updates laufen in Stackvane mit einem Fortschrittsbalken.
- Braucht ein Update dein Passwort, fragt Stackvane in einem eigenen Fenster. Es wird nur gesichert, wenn du **Im Schlüsselbund sichern** wählst.
- Manche Apps müssen vor dem Update beendet werden. Stackvane fragt dich vorher.
- Rechtsklicke auf ein Objekt und wähle **Version … überspringen**, um nicht mehr an diese Version erinnert zu werden.
- **Updates nie anzeigen** blendet alle Updates eines Objekts aus. Rückgängig machen kannst du das unter Einstellungen › **Übersprungene Versionen**.
- Rechtsklicke auf ein Update und wähle **Neue Funktionen**, um die Änderungen vor dem Aktualisieren zu sehen. Der Eintrag erscheint nur, wenn Stackvane die Seite kennt.

## Installieren und entfernen
- Klicke oben im Hauptfenster auf **+** (oder drücke **⌘N**), um **Software installieren** zu öffnen. Gib einen Namen ein oder füge eine GitHub-Adresse ein, um mit Homebrew zu installieren.
- Wenn Homebrew es nicht führt, nutze **Eigenen Tap des Autors suchen**. Vor der Installation wird die Quelle angezeigt, und nur diesem Objekt wird vertraut.
- Aktiviere **Auch im App Store suchen**, um auch Ergebnisse aus dem App Store zu sehen. Dein Suchtext wird dann an Apple gesendet. Kostenlose Apps lassen sich hier installieren, kostenpflichtige öffnen sich im App Store. Dafür ist das kostenlose Werkzeug mas nötig.
- **Mehr vom Autor von Stackvane** in der Seitenleiste zeigt weitere Apps des Autors. Fehlt Homebrew auf deinem Mac, bietet Stackvane an, das offizielle Installationsprogramm zu laden.
- Für das Terminal aktivierst du **Befehl „stackvane“ im Terminal verwenden** unter Einstellungen › Allgemein und gibst dann `stackvane help` ein.
- Klicke auf das Papierkorb-Symbol am Zeilenende (oder per Rechtsklick auf **Deinstallieren …**), um etwas zu deinstallieren. Apps werden mit den Dateien angezeigt, die sie hinterlassen; Ausgewähltes kommt in den Papierkorb. Was andere Apps mitbenutzen könnten, ist nicht vorausgewählt. iCloud-Daten und deine Dokumente bleiben unberührt. Homebrew-Objekte, die andere Pakete noch brauchen, lassen sich nicht entfernen.
- Bei jeder Datei steht, warum sie der App zugeordnet wurde. Daten, die es vielleicht nur auf diesem Mac gibt, etwa Nachrichten, Lesezeichen oder virtuelle Maschinen, werden aufgeführt, aber nicht ausgewählt. Nach dem Deinstallieren stellst du die Dateien mit **Zurücklegen** dort oder unter **Updateverlauf** wieder her, bis du den Papierkorb leerst. Eine von Homebrew entfernte App muss neu installiert werden.

## Woher Updates kommen
- **Paketmanager**: Homebrew, App Store, npm, uv, pipx, Cargo, Go, Rust (rustup), RubyGems, mise, MacPorts und VS-Code-Erweiterungen. Apps aus Setapp, pip, Nix und conda werden nur aufgelistet und ihren eigenen Werkzeugen überlassen.
- **Aus dem Web geladene Apps**: der eigene Update-Feed der App (Sparkle oder Electron), der Server des Herstellers, Community-Rezepte von OpenUpdater (einmal täglich synchronisiert), Installomator-Regeln und Daten von Homebrew Cask.
- **Selbst gebaute Apps** im Ordner, den du unter Einstellungen › Quellen › Ordner für eigene Apps festlegst: werden mit ihrem Quellordner und ihren Releases auf GitHub, Gitee, Codeberg, GitLab und ähnlichen Seiten verglichen und aus dem Quellcode neu gebaut.
- Eine Quelle ohne installierte Objekte bleibt aus und schaltet sich ein, sobald etwas auftaucht.

## Einstellungen
- **Stil**: neun Looks für die Fenster von Stackvane. **Nativ** (Standard) folgt wie der Finder dem hellen oder dunklen Modus und der Akzentfarbe deines Mac.
- **Allgemein**: Sprache, beim Anmelden starten und der Berechtigungsassistent.
- **Updateprüfung**: wie oft geprüft wird, beim Start prüfen, Mitteilungen, automatische kleine Updates für Entwicklerwerkzeuge (standardmäßig aus), Homebrew-Abhängigkeiten und Synchronisation der Community-Rezepte.
- **Quellen**: Schalte eine Quelle aus, um sie aus der Liste, der Update-Anzahl und dem Menüleisten-Licht zu entfernen.
- **Updateverlauf**: was wann aktualisiert wurde.

## Berechtigungen
- Der Berechtigungsassistent öffnet sich beim ersten Start. Später öffnest du ihn über **Einstellungen › Allgemein › Berechtigungen …**.
- **App-Verwaltung** erlaubt Stackvane, Apps beim Update zu ersetzen. **Automation** erlaubt, Apps vor dem Update zu beenden. **Mitteilungen** informieren dich über neue Updates.
- **Festplattenvollzugriff**: Nötig, um alles zu entfernen, was eine App zurücklässt. Ohne ihn gibt macOS die Daten anderer Apps nicht frei.
- Jede Taste öffnet die passende Seite in den Systemeinstellungen. Ist eine Berechtigung aktiv, steht dort ein grünes **Aktiviert**.

## Tipps
- Bist du in der GitHub-CLI (`gh`) angemeldet, nutzt Stackvane diese Anmeldung für GitHub-Prüfungen und kann so viel öfter pro Stunde prüfen.
- Ein Problem gefunden? Nutze **Einstellungen › Hilfe & Support › Problem melden …**.
