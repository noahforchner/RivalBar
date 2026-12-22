# RivalBar

Menüleisten-App für die SteelSeries Rival 3 Wireless (erste Generation) auf dem Mac, ab macOS 13.
Zeigt den Akkustand und stellt Licht, DPI, Polling-Rate, Ruhezustand und Energiesparmodus ein.

*A macOS menu bar app for the first-generation SteelSeries Rival 3 Wireless. German interface only.*

## Installieren

1. Unter [Releases](../../releases/latest) die `.dmg`-Datei laden und öffnen.
2. RivalBar auf „Applications“ ziehen und von dort starten.
3. Beim ersten Start blockiert macOS die App, weil sie nicht von Apple beglaubigt ist. Klicke dann in
   Systemeinstellungen → Datenschutz & Sicherheit auf „Dennoch öffnen“.

## Gut zu wissen

- Die Maus braucht den 2,4-GHz-Modus mit USB-Empfänger. Über Bluetooth nimmt sie keine Einstellungen an.
- Die Gen 2 wird nicht unterstützt.
- Den Akkustand schätzt die Maus selbst. Bei 1000 Hz meldet sie weniger als bei 500 Hz.

## Selbst bauen

Mit Apples Entwicklerwerkzeugen (`xcode-select --install`): `bash install.sh` baut und installiert die App,
`bash scripts/make-dmg.sh` erzeugt das DMG.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Das Protokoll stammt aus
[mousework](https://github.com/mlkonrad/mousework) (MIT, siehe [LICENSE-mousework.txt](LICENSE-mousework.txt)).
Inoffiziell, nicht mit SteelSeries verbunden.
