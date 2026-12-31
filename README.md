# Group P

Retro-Rallye gegen die Zeit: pixelig, viel zu schnell und immer kurz vorm Baum.

![Fahrt über eine verschneite Straße](docs/bilder/fahrt.png)

## Spielen

### [⬇ Group P für Windows herunterladen](https://github.com/Zusius/RetroRallye/releases/latest/download/GroupP-Setup.exe)

1. `GroupP-Setup.exe` starten und durchklicken. Administratorrechte braucht es nicht, das Spiel steht danach im Startmenü.
2. Meldet Windows „Der Computer wurde durch Windows geschützt“: „Weitere Informationen“, dann „Trotzdem ausführen“. Das Setup ist nicht signiert, deshalb kommt die Warnung.

Lieber ohne Installieren? Es gibt das Spiel auch [als ZIP](https://github.com/Zusius/RetroRallye/releases/latest/download/GroupP-Windows.zip): komplett entpacken und `GroupP.exe` starten. Beides nutzt dieselben Zeiten und dieselbe Karriere.

### [⬇ Group P für Linux herunterladen](https://github.com/Zusius/RetroRallye/releases/latest/download/GroupP-Linux.tar.gz)

Im Download-Ordner entpacken und starten:

```bash
tar -xzf GroupP-Linux.tar.gz
./GroupP/GroupP.x86_64
```

Die Linux-Version ist noch frisch und bisher nur auf einem Laptop mit Arch getestet. Controller am besten per USB-Kabel anschließen, Bluetooth ist unter Linux noch nicht bestätigt.

Gibt es eine neue Version, steht das im Hauptmenü. Unter Windows lädt und installiert das Spiel sie auf Knopfdruck selbst. Dafür fragt das Spiel beim Start einmal bei GitHub nach; über dich sendet es dabei nichts.

Du brauchst Windows oder Linux (64 Bit, etwa ab Ubuntu 22.04) und eine Grafikkarte mit Vulkan, unter Windows geht auch DirectX 12. Am besten fährt es sich mit Controller.

| | Controller (PS / Xbox) | Tastatur |
|---|---|---|
| Gas | R2 / RT | W oder Pfeil hoch |
| Bremse, rückwärts | L2 / LT | S oder Pfeil runter |
| Lenken | linker Stick | A, D oder Pfeile |
| Handbremse | X / A | Leertaste |
| Kamera | Dreieck / Y | C |
| Playlist wechseln | Steuerkreuz links / rechts | M |
| Lied wechseln | Steuerkreuz hoch / runter | N |
| Zurück auf die Strecke (+5 s) | Create / View | R |
| Neustart | Create / View halten | R halten |
| Pause | Options / Menu | Esc |

Alles außer der Pause lässt sich unter Optionen, Steuerung ändern.

## Was drin ist

- **Karriere:** Mit dem kleinen Marena 130 S anfangen, Geld und Ruf einfahren, Autos kaufen, tunen und lackieren. Sieben Autos, fünf Regionen: Heimat, Küste, Gebirge, Norden und Wüste
- **Drift:** im Warneck D36 quer über drei Rennstrecken. Es zählen Winkel und Tempo statt der Zeit, und wer den Drift hält, bekommt bis zu fünfmal so viele Punkte. Auch online
- **Zeitjagd:** 133 Strecken gegen die Uhr, nach Regionen sortiert, vom Forstweg im Schnee bis zum Salzsee in der Wüste. Bei Gewitter und Schneefront schlägt das Wetter mitten in der Etappe um
- **Daily:** jeden Tag eine neue Strecke, für alle dieselbe
- **Rallye:** sechs Etappen, der Schaden bleibt, dazwischen flickt das Team dein Auto. Auf Wunsch jedes Mal neu gewürfelt oder als Hardcore, da heißt Totalschaden raus
- **Fahrersitz:** mit Dreieck / Y oder C ins Cockpit, mit Rückspiegel, Radio und Wischern (jedes Auto mit eigenem Innenraum, weitere gibt es in der Garage)
- **Musik:** vier Playlists von Synthwave über Chiptune bis Eurobeat, fürs Menü und fürs Fahren getrennt wählbar
- **AUX:** lieber eigene Musik? Das Autoradio zeigt, was in Spotify, im Browser oder einem anderen Player läuft, und schaltet dort weiter
- **Einstellbar:** Tasten und Controller frei belegen, Beifahrer mit Stimme, Symbolen oder beidem, Fahrhilfen in vier Stufen
- **PS5-Controller:** Gas und Bremse geben Widerstand, an der Haftgrenze pulsiert die Bremse. Unter Linux noch nicht ausprobiert
- **Online-Bestenliste:** freiwillig, unter Optionen, Online, Neues Konto. Name und Passwort genügen, du bleibst angemeldet. Gesendet werden Name, Bestzeiten, Drift-Punkte und gefahrene Spur, ohne Konto nichts davon

![Drift über den Kirschblütenpass](docs/bilder/drift/gebaut/kirsche_drift.png)

![Sechs Tagesstrecken als Karte](docs/bilder/daily.png)

## Rückmeldung

Version 1.0 ist die erste Vollversion, und es geht weiter. Was nervt, was macht Spaß, wo war es unfair, lief es flüssig (welche Grafikkarte)? Schreib mir direkt oder leg ein [Issue](https://github.com/Zusius/RetroRallye/issues) an.

## Für Entwickler

Gebaut mit Godot 4.8 (GDScript). Projekt öffnen und starten, zusätzliche Dateien braucht es nicht: Geräusche, Texturen und Strecken entstehen im Code. Auch die Musik ist berechnet, `tools/music/build.py` baut sie neu. Für AUX unter Windows liegt ein kleines Hilfsprogramm samt Quelltext in `tools/radio`, für die Trigger des PS5-Controllers eins in `tools/trigger`.

- [GDD.md](GDD.md): Spielkonzept
- [docs/CONTRACTS.md](docs/CONTRACTS.md): Aufbau und Absprachen im Code
- [tools/installer/](tools/installer/): Setup für Windows (Inno Setup), gebaut mit `build.py`
- [server/](server/): Dienst für die Online-Bestenliste
