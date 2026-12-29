# Group P

Retro-Rallye gegen die Zeit: pixelig, viel zu schnell und immer kurz vorm Baum.

![Fahrt über eine verschneite Straße](docs/bilder/fahrt.png)

## Spielen

### [⬇ Group P für Windows herunterladen](https://github.com/Zusius/RetroRallye/releases/latest/download/GroupP-Windows.zip)

1. ZIP komplett entpacken (Rechtsklick, „Alle extrahieren“).
2. `GroupP.exe` starten. Installieren musst du nichts.
3. Meldet Windows „Der Computer wurde durch Windows geschützt“: „Weitere Informationen“, dann „Trotzdem ausführen“. Das Spiel ist nicht signiert, deshalb kommt die Warnung.

Du brauchst Windows (64 Bit) und eine Grafikkarte mit Vulkan oder DirectX 12. Am besten fährt es sich mit Controller.

| | Controller (PS / Xbox) | Tastatur |
|---|---|---|
| Gas | R2 / RT | W oder Pfeil hoch |
| Bremse, rückwärts | L2 / LT | S oder Pfeil runter |
| Lenken | linker Stick | A, D oder Pfeile |
| Handbremse | X / A | Leertaste |
| Kamera | Dreieck / Y | C |
| Zurück auf die Strecke (+5 s) | Create / View | R |
| Neustart | Create / View halten | R halten |
| Pause | Options / Menu | Esc |

## Was drin ist

- **Zeitjagd:** Strecken durch Wald, Moor und Berge, im Winter, Sommer, Regen, Nebel oder Schneesturm
- **Daily:** jeden Tag eine neue Strecke, für alle dieselbe
- **Rallye:** sechs Etappen, der Schaden bleibt, dazwischen flickt das Team dein Auto
- **Online-Bestenliste:** freiwillig, unter Optionen, Online, Mitmachen. Gesendet werden Name, Bestzeiten und gefahrene Spur, ohne Mitmachen nichts. Schreib dir den angezeigten Code auf: Nur damit bekommst du deinen Namen auf einem anderen PC zurück

![Sechs Tagesstrecken als Karte](docs/bilder/daily.png)

## Rückmeldung

Das ist eine Testversion. Was nervt, was macht Spaß, wo war es unfair, lief es flüssig (welche Grafikkarte)? Schreib mir direkt oder leg ein [Issue](https://github.com/Zusius/RetroRallye/issues) an.

## Für Entwickler

Gebaut mit Godot 4.8 (GDScript). Projekt öffnen und starten, zusätzliche Dateien braucht es nicht: Geräusche, Texturen und Strecken entstehen im Code.

- [GDD.md](GDD.md): Spielkonzept
- [docs/CONTRACTS.md](docs/CONTRACTS.md): Aufbau und Absprachen im Code
- [server/](server/): Dienst für die Online-Bestenliste
