# RivalBar: SteelSeries Rival 3 Wireless am Mac einstellen

Kleine Menüleisten-App für macOS, mit der du die **SteelSeries Rival 3 Wireless** (erste Generation) ohne
SteelSeries GG einstellst: Licht ausschalten oder Farbe ändern, Akkustand sehen, DPI und Polling-Rate wählen,
Ruhezustand und Energiesparmodus festlegen. Die Oberfläche folgt der Systemsprache (Deutsch, sonst Englisch).

**English:** RivalBar is a small macOS menu bar app for the **SteelSeries Rival 3 Wireless** (first
generation). Turn off the mouse light (RGB) or change its color, check the battery level, and set DPI, polling
rate, sleep timer and power saving on a Mac, without SteelSeries GG. The interface follows the
system language (German, otherwise English).

![RivalBar am Mac: Licht der SteelSeries Rival 3 Wireless ausschalten, DPI, Polling-Rate und Akku](docs/rivalbar.png)

## Installieren

1. Unter [Releases](../../releases/latest) die `.dmg`-Datei laden und öffnen.
2. RivalBar auf „Applications“ ziehen und von dort starten.
3. Beim ersten Start blockiert macOS die App, weil sie nicht von Apple beglaubigt ist. Klicke dann in
   Systemeinstellungen → Datenschutz & Sicherheit auf „Dennoch öffnen“.

**Install:** download the `.dmg` from [Releases](../../releases/latest), drag RivalBar to Applications and open
it. macOS blocks the first launch because the app is not notarized: go to System Settings → Privacy & Security
and click “Open Anyway”.

## Gut zu wissen

- Nötig sind macOS 13 oder neuer und der 2,4-GHz-Modus mit USB-Empfänger. Über Bluetooth nimmt die Maus keine
  Einstellungen an.
- Die Rival 3 Wireless Gen 2 und die kabelgebundene Rival 3 werden nicht unterstützt.
- Den Akkustand schätzt die Maus selbst. Bei 1000 Hz meldet sie weniger als bei 500 Hz.
- RivalBar sendet keine Daten ins Internet.

## Selbst bauen

Mit Apples Entwicklerwerkzeugen (`xcode-select --install`): `bash install.sh` baut und installiert die App,
`bash scripts/make-dmg.sh` erzeugt das DMG.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Das Protokoll stammt aus
[mousework](https://github.com/mlkonrad/mousework) (MIT, siehe [LICENSE-mousework.txt](LICENSE-mousework.txt)).
Inoffiziell, nicht mit SteelSeries verbunden.
