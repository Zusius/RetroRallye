# Schnittstellen (Contracts) – Group P Prototyp

Verbindliche Referenz für alle Agents. Pfade, Namen, Gruppen und Layer nicht ändern, ohne diese Datei mitzuändern.
Engine: Godot 4.8, GDScript. Konvention: Fahrzeug-Vorwärts = **-Z**, oben = +Y, Einheiten = Meter / Sekunden.

## Projekt

| Einstellung | Wert |
|---|---|
| Hauptszene | `res://scenes/main.tscn` |
| Physik-Ticks | 120/s (`_physics_process` läuft mit delta ≈ 1/120) |
| Renderer | Forward+ |
| Basis-Canvas | 960x540, Stretch `canvas_items`, Aspect `keep`, Fenster 1280x720 |
| Interne 3D-Auflösung | wählbar, Standard 640x360 (`Settings.apply_video()` setzt Größe und Skalierung von `GameView`), Nearest-Filter |

## Szenenbaum `main.tscn`

```
Main (Node, scripts/core/main.gd)
├─ GameView (SubViewportContainer, stretch, shrink 2, texture_filter nearest)
│  └─ SubViewport (480x270)
│     └─ World (Node3D)
│        ├─ Sun (DirectionalLight3D)
│        ├─ WorldEnvironment (kühler, leicht nebliger Himmel)
│        ├─ TestTrack  ← scenes/track/test_track.tscn
│        ├─ Car        ← scenes/car/car.tscn
│        └─ ChaseCamera← scenes/camera/chase_camera.tscn
└─ HUDLayer (CanvasLayer)
   └─ HUD             ← scenes/ui/hud.tscn
```

Main sucht beim Start per Gruppe das Auto (`player_car`) und den Spawn (`spawn_point`) und ruft `car.reset_to(spawn.global_transform)`. Main behandelt außerdem die Action `reset_car` (setzt aktuell auf den SpawnPoint zurück) – das Auto selbst soll `reset_car` **nicht** abfragen.
Knoten gegenseitig **immer über Gruppen** finden, nie über feste NodePaths.

## Szenen und Skripte

| Szene | Root (Name : Typ) | Skript | Zuständig |
|---|---|---|---|
| `res://scenes/car/car.tscn` | `Car` : RigidBody3D | `res://scripts/car/car.gd` (`class_name Car`) | Auto |
| `res://scenes/track/test_track.tscn` | `TestTrack` : Node3D | (optional `res://scripts/track/…`) | Strecke |
| `res://scenes/camera/chase_camera.tscn` | `ChaseCamera` : Camera3D | `res://scripts/camera/chase_camera.gd` | Kamera/HUD |
| `res://scenes/ui/hud.tscn` | `HUD` : Control | `res://scripts/ui/hud.gd` | Kamera/HUD |

### `Car` (öffentliche API, Pflicht)

```gdscript
class_name Car extends RigidBody3D
var speed_kmh: float                   # aktuelle Geschwindigkeit, jeden Physik-Tick aktualisiert
var current_surface: String = "gravel" # Schlüssel aus Car.surfaces, vom Untergrund gelesen
func reset_to(t: Transform3D) -> void  # setzt Transform, nullt lineare + Winkelgeschwindigkeit
```

Weitere öffentliche Mitglieder dürfen ergänzt werden (z. B. `rpm`, `gear`) – dann hier eintragen.

## Gruppen

| Gruppe | Knoten | Anzahl |
|---|---|---|
| `player_car` | Car-Root | genau 1 |
| `spawn_point` | Marker3D `SpawnPoint` in der Strecke (Startposition + Ausrichtung, -Z = Fahrtrichtung) | genau 1 |
| `start_line` | Area3D am Start | 1 |
| `finish_line` | Area3D im Ziel | 1 |

## Collision-Layer (3D-Physik)

| Layer | Bitwert | Name | Wer liegt darauf | Typische Mask |
|---|---|---|---|---|
| 1 | 1 | `world` | Boden, Wände, Hindernisse (StaticBody3D) | – |
| 2 | 2 | `car` | Car | 1 (world) |
| 3 | 4 | `triggers` | Start-/Ziel-/Checkpoint-Area3D | 2 (car) |
| 4 | 8 | `props` | Leitpfosten, Hütchen (leichte RigidBody3D, berühren das Auto nicht physikalisch; Treffer per Box-Erkennung in der Strecke) | 1 \| 8 |

## Untergründe (Metadaten)

Jeder befahrbare StaticBody3D trägt das Metadatum `surface` (String):

| Wert | Bedeutung |
|---|---|
| `"gravel"` | Schotter (Standard, mehr Grip) |
| `"mud"` | Matsch (träge, rutscht weit) |
| `"snow"` | Schnee (wenig Grip) |
| `"asphalt"` | trockene Landstraße (meister Grip) |
| `"asphalt_wet"`, `"gravel_wet"`, `"mud_wet"` | dasselbe im Regen und Nebel (weniger Grip) |
| `"snow_storm"`, `"gravel_snow"`, `"mud_snow"`, `"snow_deep"` | Schneesturm; `snow_deep` = Verwehung (am wenigsten Grip) |

Setzen: im Inspector „Metadaten hinzufügen“ bzw. in `.tscn` `metadata/surface = "mud"`.
Lesen (Auto): Collider des Bodenkontakts/Raycasts → `collider.get_meta("surface", "gravel")`. Fehlt das Metadatum, gilt `"gravel"`.

## Input-Actions

Alle Achsen-Actions mit Deadzone 0.1. Analogwert über `Input.get_action_strength()` bzw. `Input.get_axis("steer_left", "steer_right")`.

| Action | Gamepad | Tastatur |
|---|---|---|
| `steer_left` | Linker Stick X negativ (Achse 0, -1) | A, Pfeil links |
| `steer_right` | Linker Stick X positiv (Achse 0, +1) | D, Pfeil rechts |
| `throttle` | Rechter Trigger (Achse 5) | W, Pfeil hoch |
| `brake` | Linker Trigger (Achse 4) | S, Pfeil runter |
| `handbrake` | X / Kreuz (Button 0) | Leertaste |
| `camera_toggle` | Y / Dreieck (Button 3) | C |
| `music_list_next` / `music_list_prev` | Steuerkreuz rechts / links | M / - |
| `music_song_next` / `music_song_prev` | Steuerkreuz hoch / runter | N / - |
| `reset_car` | Back / Select (Button 4) | R |
| `pause` | Start (Button 6) | Escape |
| `restart_stage` | Touchpad-Klick (Button 20) | Rücktaste |

Tastatur nutzt physische Tasten (`physical_keycode`), funktioniert also auf QWERTZ und QWERTY gleich.

## Pixel-Look-Regeln

- 3D-Materialien: `texture_filter = Nearest` (in `.tscn`: `texture_filter = 0` auf StandardMaterial3D), kein Mipmapping für Pixeltexturen.
- Kein MSAA/FXAA/TAA – Kanten sollen pixelig bleiben.
- HUD liegt außerhalb des SubViewports (960x540-Canvas), wird also nicht mit verpixelt.

## Ordner

```
scenes/{car,track,camera,ui}   scripts/{car,track,camera,ui,core}
assets/{textures,fonts,audio}  docs/
```

## Ergänzungen nach Integration (Prototyp v0.1)

### `Car` – zusätzliche öffentliche Felder

| Feld | Bedeutung |
|---|---|
| `rpm: float`, `max_rpm: float` | Motordrehzahl, Begrenzer (= `redline_rpm`, 7500) |
| `gear: int` | -1 = rückwärts, 1–5 |
| `is_drifting: bool` | \|Schwimmwinkel\| > 12° bei > 20 km/h |
| `slip_angle_deg: float` | vorzeichenbehaftet, + = rutscht nach rechts |
| `is_grounded: bool`, `wheels_on_ground: int` | Bodenkontakt (≥ 2 Räder) |
| `boost: float` | Ladedruck 0..1 (Sound/HUD) |
| `use_player_input: bool` + `input_steer/throttle/brake/handbrake` | `false` → KI, Tests, Replays setzen die Eingaben direkt |
| `@export steering_assist`, `@export traction_control` | Fahrhilfen 0..1 (Standard 0.15 / 0.3 = Stufe LEICHT). Im Spiel nur über `set_assists()` setzen; `assists_used` merkt sich die stärksten Werte seit der Startlinie (`reset_assists_used()`), daraus entsteht das H. Traktion über `tc_cut_from` nimmt Gas nach Schwimmwinkel weg |
| `signal collided(body, point, normal, impact_speed)` | Karosseriekontakt mit Nicht-Boden-Körpern; `impact_speed` in m/s entlang der Normalen, Weltkoordinaten, > 1 m/s, max. 1× pro Körper pro 0,2 s, einen Tick verzögert |

`reset_to()` ruft zusätzlich `reset_physics_interpolation()` auf (Physik-Interpolation ist im Projekt an).

### Strecke (`TrackBuilder`, Gruppe `track`)

`get_length()`, `project_distance(world_pos) -> float`, `transform_at(d) -> Transform3D` (lokal), `surface_at(d)`, `nearest(x, z) -> Dictionary`, `terrain_height_at(x, z)`, Felder `start_dist`, `finish_dist`. Mittellinie als Path3D unter `Generated/Centerline`. Außerdem `half_width_at(d)`, `nearest_any(x, z)` (inkl. gesperrter Straßenfortsetzung), `stub_points`. Leitpfosten sind leichte RigidBody3D auf Layer 1 ohne `surface` (gelten als "gravel").

### Kamera (`ChaseCamera`, Gruppe `chase_camera`)

`cycle_mode()`, `set_mode()`, `get_mode_name()`, `snap()`, Signal `mode_changed`.


**Fahrersitz:** Im Modus `COCKPIT` ruft die Kamera jeden Tick `car.set_cockpit(true)`, in allen anderen Fällen (auch im Menü) `false`. Hat das Auto einen Eintrag in `Cockpit.ROOMS` (`scripts/car/cockpit.gd`), hängt `car.gd` den Innenraum ein, sonst bleibt die einfache Sicht mit `cockpit_offset`. Ebenen: 2 = Innenraum und Lichtkegel (Pressefotos lassen sie weg), 4 = Dach, Scheiben und Karosserie des Autos, solange man drin sitzt; nur die Fahrerkamera blendet 4 aus. `HullOpen` ist die Karosserie ohne Seitenwände und ohne das Blech unter dem Dachaufbau; Türleisten wechseln mit auf Ebene 4. Kopfbewegung: Exports `head_*` in `chase_camera.gd`. Gilt `car.in_cockpit()`, lässt das HUD Drehzahlmesser, Ladedruck und Liedtitel weg (steht im Radio) und setzt das Schadensbild über das Armaturenbrett. `settings.view` merkt sich die Kamera.

Neuer Innenraum: Funktion in `tools/cockpits/<auto>.gd`, dort in `rooms()` eintragen, `tools/build_cockpit.gd` ausführen und die fertige Szene in `Cockpit.ROOMS` nennen. Gebaut werden alle Räume, einzelne mit `-- raum=luchs_b` (dazu `ordner=…` für einen anderen Ort). Wählbar in der Garage macht ihn ein Eintrag in `ROOMS` (`car_look.gd`), das Vorschaubild dafür kommt aus `tools/cockpit_bilder.gd` nach `assets/cockpits/`. `Look.room_of()` sagt, welcher Raum gilt; in Zeitjagd und Rallye ist es der des eigenen Autos (`main._own_room()`). Der Bau gibt je Raum `Mängel` aus und die Liste muss leer sein: Geräte, die sich überdecken, unter der Kante stecken oder unten aus dem Bild ragen (`flaws()` in `kit.gd`; Bauteile aus einfachen Kisten meldet man mit `_mark()` an). Der gemeinsame Baukasten ist `kit.gd` (Käfige, Lenkräder, Hände, Uhren, Kleinteile, Anhänger). Auge, Blickwinkel, Uhrenfarben und Spiegel stehen in `info` und landen als Meta `room` im Modell. Ursprung ist das Auge des Fahrers. Das Armaturenbrett entsteht aus einer Tabelle von Querschnitten (eine Zeile je Stelle von Tür zu Tür, `_around()` ergänzt die Türen), `_sweep()` und `_dashboard()` ziehen daraus eine runde Haut samt Naht und Zierleiste. `_on(x, y)`, `_on_top(x, t)` und `_on_door(z, y, rechts)` liefern die Stelle auf dieser Fläche; ihr Ergebnis kommt in `place`, danach sitzt jedes Bauteil (`_dial`, `_vent`, `_rocker`, `_toggle`, …) schräg und tief genug im Brett. Farben mit Deckkraft 0 leuchten nachts von selbst. Geradeaus müssen alle Uhren ganz zu sehen sein (Bildrand bei 16:10, Kranz und Hände in Ruhe), nichts darf ins Brett ragen, und Lampentöpfe am Auto sind hinten zu (`tube(…, true)`), weil man sie von innen sieht. Fehlende Teile (z. B. kein Radio) überspringt `cockpit.gd`. Alle Uhren liegen auf einem gemeinsamen Zeichenblatt (`SLOTS`); die runden (`GAUGES`) werden genau so fein gezeichnet, wie sie im Bild groß sind, sonst fallen Striche aus den Ziffern, der Spiegel zeichnet nur jedes dritte Bild.

### Zeitmessung (`StageTimer`, Gruppe `stage_timer`)

`reset_run()`, `state` (READY/RUNNING/FINISHED), `ticks`, `best_ticks`, Signale `run_started`, `run_finished`, `run_reset`, `state_changed`.

### Controller-Rückmeldung (`scripts/core/haptics.gd`)

Wird von `main.gd` zur Laufzeit angehängt. Liest am Auto defensiv `speed_kmh`, `current_surface`, `rpm`, `max_rpm`, `is_drifting`, `is_grounded`.

### Main (Gruppe `game_main`)

`restart_stage()`, `reset_to_track()`, Felder `restart_hold_progress` (0..1), `last_valid_dist`; Exports `reset_penalty_sec` (5), `restart_hold_time` (1), `sample_interval` (0,25), `reset_back_distance` (8 m). Hängt zur Laufzeit `Haptics`, `CoDriver` (`scenes/codriver/codriver.tscn`) und `GhostSystem` (`scenes/ghost/ghost_system.tscn`) an.

### Zerstörbare/biegsame Objekte (Strecke)

`reset_props()`, `bend_hit(rec, away, speed)`, Array `knockables`. Bäume/Masten/Schilder tragen `metadata/bendable` und neigen sich bei `Car.collided`. Neustart über `stage_timer.run_reset` stellt alles zurück.

## Fahnentore

- `track.gates`: `{dist, xf, span, outer}`, nach Lauflänge sortiert. `_gate_spots()` wählt sie aus dem Layout: Kehren ab `GATE_ALWAYS` Grad immer, sonst nach Winkel und Abstand, mindestens `GATE_COUNT`; `_worst_shortcut()` ergänzt Tore, bis keine Abkürzung über `GATE_SHORTCUT` m offen ist.
- `scripts/core/checkpoints.gd` (Kind von main) prüft nur im laufenden Lauf, der Reihe nach. `missed(gate_dist)` setzt über `reset_to_track()` samt Strafe `GATE_RUNUP` m vor das Tor.
- Fahnen haben keine Kollision, sie neigen sich nur (`_flags`). Tests, die über die Strecke springen, müssen `checkpoints.next` hochsetzen.

## Zurücksetzen und Neustart (ab Vertical Slice, verbindlich)

- `reset_car` **kurz** (R / Share): Auto zurück **auf die Strecke** an die letzte gültige Stelle, **+5 s Strafe**, Schaden bleibt. Zuständig: `scripts/core/main.gd`.
- `reset_car` **1 s halten** oder `restart_stage`: **Neustart der Etappe** (Spawn, Zeit auf Bereit, Schaden repariert, Kulisse aufgestellt).
- Kein anderer Knoten wertet `reset_car`/`restart_stage` selbst aus. Wer beim Neustart etwas zurücksetzen muss, hört auf `StageTimer.run_reset` (Gruppe `stage_timer`).
- Main ruft beim Neustart: `car.reset_to(spawn)`, `car.repair_all()` (falls vorhanden), `call_group("stage_timer", "reset_run")`, `call_group("chase_camera", "snap")`.

## Vertical Slice – weitere Schnittstellen

### Schaden (`Car`)
`damage` {steering, engine, suspension, body} 0..1, Signal `damage_changed(damage)`, `repair_all()`, `repair(part)`, `apply_damage(part, amount, side = 0.0)`, `is_misfiring`, Exports `damage_enabled`, `damage_scale`. `reset_to()` repariert nicht. Optik vollständig unter `Car/Visual` (nur Meshes/Partikel) = `scenes/car/falke_b8.scn`, erzeugt von `tools/build_falke.gd` (nicht von Hand ändern: Skript anpassen und neu ausführen). Ein Material je Teil; Teile in `_DENT_SKIP` (car.gd) verbeulen nicht.

### StageTimer (Ergänzung)
`penalty_ticks`, `add_penalty(seconds)` (nur RUNNING), `total_ticks()`, `penalty_seconds()`, Signal `penalty_added(seconds, total_penalty_sec)`. Bestzeit, Delta, `elapsed_seconds()` und `run_finished(time_sec, …)` = Gesamtzeit inkl. Strafen. `auto_reset_on_respawn` standardmäßig aus.

### Beifahrer (`Codriver`, Gruppe `codriver`)
`notes`, `call_log`, `upcoming(n)`, `car_distance()`, `set_mode()`, `cycle_mode()` (F4), `has_voice()`, `voice_name()`, `babble_for(index)` (−1 = Ziel), Signale `note_called(index, text, dist_to_entry, speed_ms)`, `babble_started(index, text)`, `mode_changed`. Modi `both` (Standard) / `symbols` / `babble` / `off`. Ton: prozedurales Funk-Brabbeln (`scripts/codriver/babble.gd`, `RadioBabble`), keine Sprachausgabe; eigener Audio-Bus `CoDriver` (zur Laufzeit angelegt), `@export babble_volume_db` (−24). Beifahrer-Symbole im Band y 10–140 des 960x540-Canvas.

### Fahrzeug – Stabilität bei Tempo
`@export hs_stability_start_kmh` (90), `hs_stability_full_kmh` (150), `hs_yaw_damping` (9000), `hs_rear_grip_bonus` (0,06), `hs_rear_grip_start_kmh` (110); optionaler Schlüssel `tail_rear` in `surfaces`.

Bremse: `brake_grip_limit` (0,82, geradeaus) und `brake_grip_limit_steering` (0,4 bei vollem Einschlag, „Kurven-ABS“ inkl. Motorbremse). Drift: Schlüssel `power_slide` in `surfaces` (nur Schotter, 0,32) mit `power_slide_start_deg`/`full_deg`/`end_deg` (8/18/32) und `power_slide_damping` (3000, beruhigt den Winkel; ab etwa 7000 hält der Drift von selbst, nicht gewollt), `power_slide_full_throttle` (0,55 = ab gut halbem Gas volle Wirkung) und `power_slide_countersteer_deg` (−4: voller Gegenlenk-Ausschlag bleibt knapp unter dem Schwimmwinkel, damit zu viel Gegenlenken den Drift nicht sofort abreißt).

### Ghost und Bestenliste (Gruppe `ghost_system`)
`show_panel()`, `toggle_panel()` (Tab), `set_ghost_enabled()` (G), `last_place`. Dateien `user://leaderboard.json` (format 1, Top 10 je Etappe, time_ms inkl. Strafe) und `user://ghosts/<stage>_<id>.json` (30 Hz, nur Top 3). Klapptafel (`leaderboard_panel.gd`, `show_list(...)`) im Bereich y 204–492: eigene Zeit, persönliche Bestzeit, Top 5 mit Abstand. Fürs HUD: `best_ticks()` (gespeicherte Bestzeit, −1 = keine), `ghost_ticks_at(dist)` (Ghost-Zeit in Ticks inkl. Strafe bei Lauflänge dist, −1 = unbekannt).

### Bildschirmaufteilung (960x540)
Oben links Zeit, Live-Abstand, Strafe · oben mittig y 10–140 Beifahrer-Symbole · y 148–202 ZIEL/NEUSTART · Mitte y 204–492 Klapptafel · y 502–520 Tastenhinweis im Ziel · rechter Rand Streckenlinie · unten rechts Drehzahlmesser und Ladedruck · unten links Schaden (nur bei Schaden) · links ab y 116 Debug (F3, Standard aus).
HUD und Beifahrer-Symbole zeichnen über `scripts/ui/pixel_canvas.gd` im 480x270-Raster (Pixelschrift, Palette). Rot = Gefahr, Blau = Turbo/Ghost. Die Ladedrucknadel zittert über `CarAudio.engine.flutter()` (0..1) im Takt des Turbo-Flatterns.

### Fahrzeug – Kollision (Exports, Gruppe "Kollision")
`obstacle_friction` (0,25), `obstacle_max_separation` (0,5), `obstacle_restitution` (0,1), `obstacle_max_separation_cap` (1,5), `obstacle_max_yaw_kick` (0,15, nur Kontaktanteil), `obstacle_max_tilt_kick` (0,5), `obstacle_align_margin_deg` (2): Kontakt mit festen Hindernissen dreht das Auto höchstens bis parallel. Leitplanke: glatte Trimesh-Wand + Pufferboxen, bounce 0, friction 0,3.

## Fahrzeugsound (scenes/audio/car_audio.tscn, Gruppe `car_audio`)
Von main.gd als Kind "CarAudio" instanziert; findet das Auto über `player_car`. Prozedural (AudioStreamGenerator), 2D-Wiedergabe. Exports: `enabled`, `engine_volume_db`, `surface_volume_db`, `impact_volume_db`, `codriver_duck_db` (0 = kein Ducking; Motor/Turbo stehen im Vordergrund). F6 = Motor stumm.
Busse (default_bus_layout.tres): Master (HardLimiter −0,5 dB) ← Music (−8), SFX (−12) ← Engine (+3), Surface (−3), Impacts (−1); CoDriver (−24, Funk ist nebensächlich, Symbole tragen die Info; Pegel setzt codriver.gd) → Master. Menü-Lautstärkeregler regeln diese Busse.

Musik: `scripts/audio/music.gd`, ein Knoten an der Wurzel des Baums (`Music.of(tree)`, wie `Online`), läuft beim Szenenwechsel weiter. Zwei Spieler (`menu`, `drive`), `place` setzt `main._set_driving()`, `preview` die Seite MUSIK, `notice_t` ist die Restzeit der Anzeige im HUD. Neue Playlist: Eintrag in `LISTS`, Schlüssel in `Settings.PLAYLISTS`, Dateien `assets/audio/music/<playlist>_<lied>.ogg`. Die Stücke stehen als Akkorde und Melodien in `tools/music/songs.cpp`; `python tools/music/build.py <godot> [Nummern]` berechnet sie neu und wandelt sie um (alle gleich laut, −14 LUFS). Das Programm bricht ab, wenn ein Takt nicht 16 Schritte hat, und meldet lange Töne neben dem Akkord.

AUX: `scripts/audio/player_link.gd` fragt, was in Spotify, im Browser usw. läuft (`state`, `artist`, `title`, Signal `changed`, `send("n"/"p"/"a"/"s")` für weiter, zurück, abspielen, Pause). `music.gd` schaltet es nur an, solange ein Platz auf `aux` steht. Unter Windows spricht es über Ein- und Ausgabe mit `GroupP-Radio.exe` (Quelltext und Bau: `tools/radio/`, im Editor wird die Datei von dort genommen), unter Linux mit `busctl` (MPRIS). Aus der Leitung nur lesen, wenn `get_length()` etwas meldet. Fremde Titel gehen durch `PixelCanvas.plain()` und werden mit `foreign = true` gezeichnet, damit auch Japanisch oder Kyrillisch erscheint. Dateien nie `aux.*` nennen, das kann Windows nicht.

Veröffentlichen: Windows und Linux exportieren, `docs/LIESMICH.txt` in beide Ordner legen, bei Windows zusätzlich `tools/radio/GroupP-Radio.exe` und `tools/trigger/GroupP-Trigger.exe` neben `GroupP.exe`. Fehlt die erste, zeigt AUX „KEIN SIGNAL“, ohne die zweite bleiben die PS5-Trigger locker.

### Hauptmenü und Pause
`main.gd`: `open_main_menu()`, `start_stage()`, Export `start_in_menu` (false = Tests starten direkt am Start). Im Hauptmenü sind HUD, Beifahrer und Ghost-System aus, das Auto steht als Kulisse. `pause` hält den Baum an. `scripts/ui/main_menu.gd` zeichnet und meldet nur Signale; Bedienung über `ui_*` (X/O werden dort ergänzt) und Maus. `scripts/core/settings.gd` speichert in `user://settings.cfg` Lautstärken (0–10, 7 = Grundmischung) die Stufen der Fahrhilfen (`ASSISTS`, 0–3, 1 = Standard) und den Spielernamen (`player`; leer = Menü öffnet zuerst die Seite `NAME`). `scripts/ui/flip_board.gd`: gemeinsame Klapptafel-Bausteine.

## Rallye

- `scripts/core/rally.gd` hält den Stand statisch (übersteht den Szenenwechsel) und speichert ihn in `user://rally.json`: `LEGS` (Etappe, Zustand), `SERVICE_AFTER`, `BUDGET`, `FULL_MINUTES`. Ändern sich Etappen oder Regeln, `RUN` hochzählen, sonst vergleicht die Bestenliste Ungleiches.
- `Rally.driving` = diese Fahrt gehört zur Rallye. Dann: kein Neustart, kein Ghost, kein Eintrag bei der Zeitjagd, `best_ticks()` liefert die Etappenzeit der besten Rallye.
- `Rally.on_stage` steht ab der Startlinie in der Datei; wird sie so geladen, ist die Rallye verworfen.
- Schaden: `Car.get_damage_state()` / `set_damage_state()` (JSON-tauglich, samt Dellen).
- Service: `Stages.with_service = true` hängt in `get_def()` hinter das Ziel ein gerades Stück Straße (`finish_at`, `service_at`). `track.service_park` ist nur dann gesetzt. `holds(car)` = steht in der Box, dann öffnet `main.gd` (`_arrive_at_service`) die Service-Seite. Steht beim Laden noch ein Service an, setzt `start_stage()` das Auto direkt ins Zelt.
- Hardcore: `Rally.hard`, gefragt wird immer `is_hard()` (gilt nur, solange eine Rallye fährt). `main._on_damage()` ruft bei `is_wreck()` `wreck()` und `car.kill_engine()`, danach zeigt `STANDING` den Totalschaden. Eigene Kennung `RUN_HARD`, `Rally.run_id()` liefert die passende.
- Zufalls-Rallye: `scripts/core/random_rally.gd`, `plan(nummer)` = sechs Etappen, `times()` = Gegnerzeiten, `standing()`/`place()` = Stand. Die erzeugten Strecken heißen `zufall_<nummer><etappe>` und kommen aus dem Generator der Tagesstrecke (`Daily.data`). Wer `plan()`, `WEATHER`, die Karrierestrecken oder den Generator ändert, ändert, was hinter einer Nummer steckt.
- Reparatur: Plan = Teil -> Minuten. `Rally.repair()` und `finish_service()` speichern sofort, `service_show.gd` zeigt danach nur die Szene (`part_done`, `finished`, `skip()`). Die Hebebühne (`car_lift.gd`) gehört zum Serviceplatz, misst die Unterseite des Autos selbst und passt damit unter jedes Modell. Den offenen Motorraum macht `scripts/car/engine_bay.gd`: schneidet die Haube samt Lackdesign aus `Hull`, `Underbody`, `Hood…` und `D_…` heraus und gibt mit `restore()` die alten Meshes zurück, solange darf niemand den Lack ändern. `service_ms` bleibt als Feld bestehen (immer 0), weil Bestenliste und Server es kennen.
- Ablauf in `main.gd` (`_on_rally_leg`, `_on_run_finished`, `_show_standing`), Seiten `RALLY`, `STANDING`, `SERVICE` in `main_menu.gd`. Eintrag in der Bestenliste mit `legs` und `service_ms`.

## Daily

- `scripts/track/daily.gd` baut aus der Kennung `daily<VERSION>_JJJJMMTT` eine Etappe im Format von `Stages.DATA`; `Stages.get_def(id)`, `title()`, `run_id()` und `run_title()` kennen sie. Etappendaten immer über `get_def()` holen, nicht über `DATA`.
- Alles kommt aus `_rng(id, salt)`. Jede Änderung an Reihenfolge oder Anzahl der Zufallswerte, an Bausteinen oder Prüfung ändert alle Tage: dann `VERSION` und `PREFIX` hochzählen.
- `_check()` nennt den Grund, warum ein Verlauf verworfen wird (Abstände der Kehren wie bei Passstraße und Talfahrt).
- Erster Versuch: `user://daily.json` (Kennung -> ms, -1 = nicht im Ziel), geschrieben von `main.gd` an Start- und Ziellinie. Ghosts vergangener Tage räumt `open_main_menu()` über `Leaderboard.drop_ghosts()` weg.

## Karriere

- `scripts/core/career.gd` hält Ruf, Geld, Ergebnisse, die eigenen Autos (`cars`, gefahren wird `car`; `car_state` ist der Schaden daran) und die laufende Rallye (`event`), gespeichert in `user://career.json`. Die Etappen selbst fährt `rally.gd`: `Career.enter()` setzt `Rally.career`, `plan`, `services`, `path` (`user://career_rally.json`) und `rival_legs`, `Rally.use_normal()` stellt auf die normale Rallye zurück (Hauptmenü, Menüpunkt Rallye). Deshalb überall `Rally.plan` und `Rally.services` benutzen; `LEGS` und `SERVICE_AFTER` gelten nur für die normale Rallye.
- Gegner sind nur Zeiten: `_roll_times()` legt sie beim Losfahren für alle Etappen fest (`PAR` je Etappe und Wetter, mal `FIELD`, Können, Tagesform, Pannen, Ausfälle). `DRIVERS[0]` ist der Rivale und fällt nie aus.
- `PAR` kommt aus `scripts/core/pace.gd` (Kurventempo aus Krümmung und Untergrund, geeicht an echten Bestzeiten). Dieselbe Rechnung verteilt die Zeit des Rivalen auf die Strecke, daraus zeigt `hud.gd` jeden Kilometer den Abstand. Ändern sich Strecken oder Fahrverhalten: `PAR` neu messen.
- `Career.settle()` bucht sofort nach der letzten Etappe, Kassenbon und Endstand zeigen nur noch an. `abandon()` beim Aufgeben: Startgeld weg, Schaden bleibt.
- Karriere-Etappen (`k_…`) stehen in `scripts/track/career_stages.gd` und entstehen mit den Bausteinen aus `daily.gd` aus festen Startwerten. Änderungen am Generator ändern auch sie.
- Seiten in `scripts/ui/career_pages.gd` (`WORLD`, `REGION`, `ENTRY`, `RECEIPT`, dazu `paint_standing()`); `main_menu.gd` reicht Eingaben und Zeichnen durch.
- Karten: `scripts/ui/career_map.gd` rechnet Gelände, Farben und Wald aus festen Startwerten (`prepare()` im Hintergrund, sobald das Hauptmenü offen ist) und zeichnet das 3D-Modell einmal in einen SubViewport. Orte stehen als Kartenpunkte in `career_pages.gd` (`LANDS`, `PLACES`), `spots()` liefert die Bildpunkte. Neue Straßen nur in `Land.ROADS` eintragen: `_clear_roads()` trägt alles ab, was sie aus Sicht der Kamera verdecken würde.
- Autos: `scripts/car/car_kit.gd` enthält Autos, Tuningstufen und Reifen als Daten, `Car.set_kit(kit)` baut das Auto um. Die Schlüssel (`wiesel`, `falke`, …) sind Arbeitsnamen, im Spiel steht `title`. Ein leeres Kit ist der Falke (Kessler B8) im Serienzustand; nur `main.gd` (in der Karriere) und das Karrieremenü setzen etwas anderes, `open_main_menu()` setzt zurück. Neue Fahrwerte, die ein Kit ändern soll, in `TOUCHED` eintragen, mit dem Gewicht wachsende in `BY_MASS`. `CARS[..].shape` beschreibt die Karosserie für den Rest des Spiels: Stoßkörper, Lampenabstand, Schilder in der Garage, `mid` = Mittelmotor (dann öffnet der Service hinten). `set_kit()` kann den Knoten `Visual` austauschen: Verweise auf Teile und Räder danach neu holen.
- Beulen: Was zusammengehört (Front mit allen Lampen, Stoßstange, Heck, Flügel), verrutscht als Gruppe, siehe `_DENT_GROUPS` in `car.gd`. Neue Anbauteile dort eintragen, sonst hängen sie nach einem Unfall in der Luft.
- Neues Auto bauen: Skript nach `tools/build_dachs.gd` oder `build_luchs.gd` schreiben, beide erben von `tools/build_form.gd` (Rumpf, Verbreiterungen, Kabine, Lampen, Flügel nach Maßen). Teilenamen wie beim Falken, sonst greifen Lack, Beulen und Lampen nicht. Ein hohes Auto mit großen Rädern macht `build_skorpion.gd` vor: Karosserie um `LIFT` anheben, in `CARS` dazu `shape.lift` (Stoßkörper) und `shape.eye` (Kameras, Licht, Schilder). Dann Eintrag in `CARS` mit Fahrwerten, `STOCK` in `car_look.gd`, neue Teile in `_DENT_SKIP` oder `_DENT_GROUPS`, und ein Eintrag in `engine_bay.gd` (`BAYS`: Lage der Haube, Motor und Farben; ohne Eintrag bleibt die Haube im Service zu). Kombis setzen `HATCH = true` (Dachspoiler statt Heckflügel, siehe `build_elch.gd`); was nur ein Auto im Lack trägt, baut es in `_own_designs()` (Teil `D_<design>_…`, siehe `build_kranich.gd`). Fahrwerte auf nassem Matsch prüfen: unter etwa 15 Prozent Vorderradantrieb kommt ein Auto dort nicht mehr sauber durch.
- Optik: `scripts/car/car_look.gd` färbt nach den Grundfarben der Modelle und den Teilenamen aus `tools/build_falke.gd`; `tools/build_wiesel.gd` erbt davon, `build_form.gd` vom Wiesel. Lackdesigns, Flügel, Lampen, Dachteile und Felgen liegen in `scenes/car/<auto>_extras.scn` (`tools/build_extras.gd`, läuft bei allen Bauskripten mit); Namen wie `L_sechs_0` = Art, Wahl, Rest. `car.gd` nimmt neue Teile nach jedem Umlackieren in `_body_parts` auf; was an Front oder Flügel hängt, steht in `_group_of()`.
- Tachos: `scripts/ui/dials.gd` zeichnet alle Varianten, im HUD und als Vorschau in der Garage.
- Wetter: `RALLIES[..].legs` nennt Vorhersage, anderes Wetter und dessen Wahrscheinlichkeit. Gewürfelt wird in `start()`, das Ergebnis steht in `event.weather` und wird vor der Etappe nicht verraten. Reifen: `tires_due()` und `choose_tires()`, gültig bis zum nächsten Service.
- Garage, Optik und Reifenwahl: `scripts/ui/garage_pages.gd`, der Raum dahinter `garage_room.gd` (eigene 3D-Welt mit einer Kopie des echten Autos).
- Probefahrt: `Career.test` hält Auto, Reifen und Zeiten nur im Speicher, `Rally.testing` ist währenddessen wahr (`Rally.driving` nicht). `Rally.off_board()` = keine Bestenliste, keine Ghosts, kein Netz. Strecke `k_probe`; `main.gd` führt über `_end_test()` zurück zur Reifenwahl.
- Nach der letzten Etappe: `STANDING` → `PODIUM` → `PAPER` → `RECEIPT`. `settle()` legt alles dafür in `Career.last` ab, `event` ist ab dem Podest schon leer. `track/podium.gd` steht nur, solange die Seite offen ist (`main._update_podium()`), das echte Auto ist dann unsichtbar.
- Pressefotos: `core/press.gd` rendert je Art (`crash`, `jump`, `drift`, `finish`) ein Einzelbild und legt es in `Career.moments` (nur im Speicher). `ui/newspaper.gd` wählt die Schlagzeile in `write()` und rastert das Foto. Getroffene Dinge erkennt er am Meta `thing` der festen Körper aus `track_builder.gd`; Sichtbares, das nicht aufs Foto soll, kommt auf Ebene 2.
- Regionen: `RALLIES[..].region` (0 Heimat, 1 Küste), `BUILT_REGIONS`, `region_open()`, `FIELD` je Region. Karten und Orte stehen in `career_map.gd` (`home`, `coast`) und `career_pages.gd` (`REGION_PINS`, `REGION_PLACES`, `MAPS`).
- Karrierezeiten gehen nicht in Bestenlisten und nicht ins Netz.

## Gelände auf mehreren Kernen

`track_builder.gd` rechnet Höhe und Farbe des Geländes über `rows_in_parallel()`. Alles, was darin aufgerufen wird (`nearest_any`, `_terrain_height`, `Landscape.open_height`, `ground_color`, `bank_look` …), darf nur lesen: keine Zwischenspeicher, keine Knoten, kein `rng`.

## Online-Bestenliste

- `scripts/save/online.gd` hängt als Knoten `Online` unter `/root` (`Online.of(tree)`) und übersteht den Szenenwechsel. `SERVER_URL` leer = alles Online ausgeblendet; nicht angemeldet = es wird nichts gesendet.
- `submit(stage, entry, ghost)` reicht nur Verbesserungen ein, wartende Läufe liegen in `user://online_queue.json`. Meldet `submitted` (Platz auf der Zieltafel) und `board_loaded`.
- Den Schlüssel erzeugt das Spiel und speichert ihn vor dem Senden (`_prepare_key`), damit eine verlorene Antwort niemanden aus seinem Namen aussperrt.
- Antwortet der Server mit 401, meldet sich das Spiel ab (`lost`), behält aber die wartenden Läufe bis zur neuen Anmeldung mit demselben Namen. Das Passwort wird nie gespeichert, nur der Schlüssel. Ein Lauf, der am Server scheitert, stellt sich hinten an; 400 und 413 verwerfen ihn. Ausnahme `bad_stage`: Der Server ist noch älter als das Spiel, der Lauf bleibt liegen und geht beim nächsten Start noch mal raus. Läufe über `MAX_SAMPLES` gehen gar nicht erst raus.
- `rank()`: kleiner ist besser, die Zeit in ms oder beim Driften die Punkte mit Minus davor. So stehen sie auch in `sent` und in der Datenbank des Servers.
- Server, Prüfregeln und Schnittstelle: `server/README.md`. Neue Etappen dort eintragen, sonst lehnt der Server sie ab.

## Zeitjagd nach Kategorien

- `scripts/core/time_trial.gd`: `GROUPS`, `stages(gruppe)`, `weathers(etappe)`, `weather_for(etappe, wunsch)`, `kit(etappe, wetter)` = Falke mit festen Reifen. Klassiker = `Stages.ORDER` mit jedem Wetter, der Rest kommt aus `Career.RALLIES`.
- Längen, Wetter und Reifen stehen in `scripts/track/time_trial_data.gd`. Die Datei schreibt `tools/zeitjagd_daten.gd`; nach Änderungen an Karriere-Strecken neu laufen lassen, mit `--server` kommt auch die Liste für `server.py` heraus.
- `Stages.split_run(kennung)` zerlegt `"k_hirschwald_regen"` wieder in Etappe und Wetter, `Stages.weather_word()` ist der Name fürs Menü.
- `main.gd`, `_stage_kit()`: welches Auto gerade gefahren wird (Drift, Probefahrt, Karriere, Zeitjagd).

## Menü

- `Page.MAIN` hat nur vier Punkte, die Modi stehen auf `Page.PLAY`. Kamera je Seite: `MENU_VIEWS` in `main.gd` (Winkel ums Auto, Abstand, Höhe), der Schwenk dazwischen läuft in `_update_menu_camera()`.
- Reiter (Bestenliste) und Kategorien (Zeitjagd) wechseln über die Aktionen `tab_prev` und `tab_next` (L1/R1, Q/E).
- `scripts/core/controls.gd`: Tastenbelegung. `settings.gd` lädt und speichert nur Abweichungen von `project.godot` (`[keys]`, `[pad]`). Knopfnamen für Hinweise immer von dort (`Controls.ok()`, `key_text()`, `pad_text()`), nie fest in den Text schreiben.
- `scripts/save/update.gd`: fragt einmal je Start `releases/latest` bei GitHub, aus dem Editor heraus nie. `install()` lädt `GroupP-Setup.exe` nach `user://update`, vergleicht Größe und SHA-256 mit den Angaben von GitHub (`digest`) und startet es erst dann. Die Adresse baut das Spiel selbst aus der geprüften Versionsnummer. Neben der EXE liegt `unins000.exe` = installiert, dann läuft das Setup mit `/SILENT /update=1` durch und startet das Spiel wieder.
- Setup: `tools/installer/groupp.iss`, gebaut mit `python tools/installer/build.py` nach dem Export. Die `AppId` darf sich nie ändern, sonst steht das Spiel doppelt unter Apps. Bei jeder Veröffentlichung muss `GroupP-Setup.exe` mit genau diesem Namen dabei sein, sonst öffnet „Neue Version“ nur den Browser. Tests immer mit `--daten ORDNER` bauen, damit beim Deinstallieren nie der echte Spielstand gemeint ist.
- Versionsnummer: Verglichen wird mit `application/config/version` in `project.godot`; bei jeder Veröffentlichung dort **und** in `export_presets.cfg` hochzählen, sonst meldet sich das Spiel selbst als veraltet.

## Etappen und Landschaft

- `scripts/track/stages.gd`: alle Etappen als Daten (`DATA`, Reihenfolge `ORDER`): Verlauf, Abzweig, Hang, Zuschauer, Häuser, Gipfel, Wiesen, Platz im Hauptmenü (`menu_dist`). `Stages.current` = gebaute Etappe. Neue Etappe = neuer Eintrag.
- `track_builder.gd` baut in `scenes/track/test_track.tscn` die Etappe `Stages.current` (Szenen- und Knotenname sind historisch). `run_id` am Track-Knoten bestimmt Bestenliste und Ghosts.
- Zustände: `Stages.CONDITIONS` / `Stages.condition` ("winter", "sommer", "regen", "nebel", "sturm", "gewitter", "einbruch"; `Stages.HARD` = die schweren). `Stages.run_id(etappe, zustand)` = Kennung; Winter behält die alte (`"forstweg"`), sonst `"forstweg_regen"`. Im Layout und in `surface_at()` heißt die Landstraße immer `"snow"`; ob Schnee liegt, sagt `TrackBuilder.snowy`, den Körper-Untergrund liefert `_real_surface()`. `weather.gd` setzt Himmel, Licht, Nebel und Regen.
- Wetterwechsel: `Stages.CHANGE` nennt Himmel vorher und nachher und was aus jedem Untergrund wird (`gewitter`, `einbruch`; im Menü heißt der zweite Schneefront). `track.change_at(d)` = 0 bis 1 nach Lauflänge, sonst hängt nichts davon ab. `weather.gd` mischt Himmel und Ton, stellt über `track.show_change()` den Boden um und gibt dem Auto `turn` und `turn_to`; `car.gd` mischt daraus den Grip (`_surface_now()`). Das Auto kennt den alten Untergrund, solange `turn` höchstens 0,5 ist, danach den neuen.
- Schneesturm: `TrackBuilder._build_drifts()` legt Verwehungen als eigene Körper `RoadDrift…` auf die Fahrbahn (`drifts`), `weather.gd` drückt das Auto mit Böen (`gusts`, nur vom Ort abhängig). Der Beifahrer sagt bei `Stages.HARD` früher an (`main.gd`).
- Seitliche Treffer an festen Hindernissen schieben das Auto nur waagerecht (`car.gd`, `_soften_obstacle_contact`). Metadatum `soft` am Körper (Heuballen) = weniger Schaden (`soft_damage_factor`), Treffer an der Fahrzeugseite zählen mit `side_damage_factor`.
- Ziel: `finish_bale.gd` bremst das Auto hinter dem Straßenende über seine Geschwindigkeit ab (kein Kollisionssignal, kein Schaden); das Gelände ist dort bis 26 m eben (`_terrain_height`).
- Bestenliste im Menü: links/rechts = Strecke, hoch/runter = Wetter (beim Daily: Tage), Reiter = Kategorie. Angemeldete sehen zuerst die Online-Liste, sonst die lokale.
- Wasser: `TrackBuilder.water_at(global)`; `car.gd` senkt damit den Grip je Rad (`wet_tire_loss`, `wet_tire_dry_length`), `splash.gd` macht Tropfen und Geräusch.
- Etappenwechsel: `main.gd` setzt `Stages.current` und `Stages.autostart` und lädt die Szene neu; danach startet die Etappe direkt.
- `landscape.gd`: Gelände in drei Stufen (fein bis 55 m, 10-m-Raster bis 290 m, beide befahrbar; 50-m-Raster mit Bergen nur Kulisse), Wald, Häuser, Streckenrand. Bäume bis 24 m neben der Strecke sind fest.
- Mehrere Schneeabschnitte sind möglich (`_snow_ranges()`); Leitplanke und Hang nur am ersten. `merge` baut eine Einmündung zurück auf die Straße (gespiegelter Abzweig, `_stubs`). `loop`, `lake`, `stream`, `birch` siehe Kopf von `stages.gd`; See und Bach haben keine Kollision (Wasser siehe `water_at`).
- Bergstrecke (`slope: true`, Passstraße): `landscape.gd` mittelt die Grundhöhe aus allen Straßenteilen im Umkreis von 110 m (`_slope_base`), dazu `rails`, `walls`, `tilt`, `valleys`, `bare`, `tree_line`, `masts_to` (siehe Kopf von `stages.gd`). `hang` entfällt dort. Leitplanken baut `_build_rail(von, bis, Seite, Name)`. Leitpfosten und Hütchen sind eingefroren, bis das Auto sie trifft.
- `terrain: "valley"` (Teststrecke): Mittellinie, Geländeform und feste Hindernisse nicht ändern, sonst passen alte Zeiten und Ghosts nicht mehr.
- `surface.gdshader`: Untergründe laufen auf Fahrbahn und Boden pixelweise ineinander aus (`SURFACE_BLEND` m vor und hinter dem Wechsel). Reine Optik; `current_surface` und Geräusche wechseln am Körper (`metadata/surface`). Der Grip jedes Rads gleicht sich über `surface_blend_length` (12 m, `car.gd`) an, aber nur beim Wechsel zwischen Fahrbahnkörpern (`metadata/road`); neben der Strecke gilt er sofort.
- Bergab-Etappen: `start_height` = Höhe am Start (sonst 0).
- Menü: Signal `start_requested(stage_id, condition)`, `boards` = Bestenlisten je `run_id`.

## Drift, Licht, Bild und Ton

- Drift = Zeitvorteil, keine Punkte: `slide_push`/`slide_turn` in `car.gd` ziehen das Auto quer mit Gas zur Nase, danach gibt `_update_drift_kick()` je Sekunde Drift `drift_kick_gain` Sekunden Schub (`drift_kick_torque`, höchstens `drift_kick_max`). `slide_loss_slow`/`slide_loss_fast` nehmen im Querstehen Antrieb weg; Verlust, `slide_push` und Schub hängen zwischen `slide_slow_kmh` und `slide_fast_kmh` vom Tempo ab. Anecken und Zurücksetzen löschen ihn.
- `car.gd`: Schlüssel `brake` in `surfaces` = Anteil des Grips für die Fußbremse. `front_grip_factor` nicht über 1,05: ab 1,1 bricht das Heck beim Lupfen über 90 km/h aus.
- Baum, Mast, Schild (`bendable`): `_slip_past_pole()` schiebt das langsame Auto mit Gas daran vorbei, `_is_rehit()` verhindert neuen Schaden an derselben Stelle.
- `car.set_lights(on, strength)`: Scheinwerfer, eingeschaltet von `main.gd` bei Regen, Nebel und Sturm. Die sichtbaren Strahlen macht `scripts/car/light_beams.gd`: einer je leuchtender Lampe am Auto (`Headlight…`, `PodLamp…`, `L_…_lampN`), direkt ab dem Glas; kaputte Lampen strahlen nicht, abgeklebte gelb. Wie deutlich sie sind, steht je Wetter in `HAZE`.
- `Settings.set_background()` schaltet den Ton ab, wenn das Fenster nicht im Vordergrund ist. F11 wechselt Fenster/Vollbild.
- `haptics.gd` sendet nur bei Änderungen und höchstens alle `SEND_MIN` Sekunden, damit beim Abreißen der Verbindung keine Pakete offen sind.
- PS5-Trigger: `scripts/core/triggers.gd`, nur statisch. `haptics.gd` ruft beim Fahren `drive()`, die Seite STEUERUNG `preview()`, alle anderen `off()`. Das Paket baut `report()`, weitergereicht wird es unter Windows von `GroupP-Trigger.exe` (`tools/trigger/`, dort steht das Protokoll), unter Linux von `/bin/sh` nach `/dev/hidraw…`. Es enthält auch die laufende Vibration, sonst schaltet es sie ab. `car.brake_limit` = Fußbremse an der Haftgrenze. Testen ohne Controller: `fake_pad` und `fake_helper` setzen; `build.py --probe ORDNER` baut eine gesprächige Fassung.

## Ghosts anderer Spieler

- `ghost_run.gd`: eine Spur zum Abspielen (`pose()`, `xf()`, `last_tick()`), für den eigenen Ghost und die anderen.
- `rival_ghosts.gd` (Kind `Rivals` von `GhostSystem`): `load_for(stage, own_ms)` holt die Bestenliste, `choose()` wählt höchstens drei (die nächsten vor der eigenen Zeit), neue Gegner kommen erst beim nächsten Start auf die Strecke. `main.start_stage()` ruft `GhostSystem.load_rivals()`; nach einer neuen Online-Bestzeit wird neu gewählt. In der Rallye fährt niemand mit.
- `GhostSystem.mode`: 0 aus, 1 eigener, 2 Gegner (`Settings.video.ghosts`). `name_tags()` liefert dem HUD Name, Farbe, Auto und Spur. `hud.gd` zeichnet daraus Pfeile, einen Namen und die Liste (`_paint_rivals()`) auf einer feineren `PixelCanvas` (`grid` 640x360).
- `GhostRun.build_split()` rechnet die Zeit je Streckenmeter über mehrere Ticks verteilt aus, `ticks_at(dist)` liefert -1, solange die Stelle noch fehlt.
- `Online.load_ghost(stage, entry, done)`: `GET /v1/ghost`, gemerkt bis zum Beenden, ausgepackt im Nebenthread. Kennt der Server den Aufruf noch nicht, fährt nur der eigene Ghost.

## Küste

- Etappen am Meer haben in den Etappendaten `sea` {side, level} und `zones` [[von m, bis m, Art]]. `scripts/track/coast.gd` macht daraus Uferlinie, Höhe, Bodenfarbe und Bewuchs (Werte je Art in `ZONES`); `Landscape` fragt nur an wenigen Stellen `coast` ab. Ohne `sea` ändert sich nichts, alte Strecken bleiben bitgleich.
- Kulissen: `coast_props.gd` baut je Zone aus Klötzen (`coast_batch.gd` fasst sie zu wenigen Netzen zusammen), Bewegtes steht in `coast_life.gd` (Möwen, Leuchtfeuer, Wellen, Sperren am Rundkurs). Wasser: `sea.gdshader`.
- Erzeugt werden die Etappen in `coast_stages.gd`. Die Art (`KINDS`) teilt sich den Namensraum mit den Arten in `career_stages.gd`: keinen Namen doppelt vergeben, sonst wird eine alte Strecke neu gewürfelt. Die Strecke läuft höchstens `MAX_HEADING` Grad quer zur Küste.
- Eigene Fahrbahnen: fünfter Wert im `layout` (`sand`, `cobble`, `planks`), Physik in `Car.surfaces`. Untergrund an einer Stelle: `track.road_at(d)`. `junction = -1` = kein Abzweig.
- Rundkurs: `lap` (Länge), `laps`, `lap_end` (Weiche zum Ziel). Die Lauflänge zählt über alle Runden weiter, gebaut wird nur einmal (`passed_twice()`); welche Runde gemeint ist, entscheidet `_this_lap()` nach dem bisherigen Weg des Autos.
- Wetter nur für die Karriere: `wind` (trocken, Böen wie im Sturm) und `nacht` (Regen im Dunkeln). Nasse Zustände stehen in `Stages.WET`.

## Gebirge

- Etappen im Gebirge haben `alps` {side (+1: Tal rechts), floor (Talboden), lake (Wasserspiegel)} und `zones` wie an der Küste, dazu `slope: true`. `scripts/track/alps.gd` erbt von `coast.gd` und ersetzt Zonen (`ALPS`), Höhe, Bodenfarbe und die Frage, ob das Auto abgestürzt ist (`sunk()`, `FALL` m unter der Straße). `Landscape.coast` ist dort ein `alps.gd`.
- Unter Brücken fällt das Gelände auch unter der Fahrbahn weg (`under()`); es tragen die Platten aus `alps_props.gd`. `track.roofed(d)` = im Tunnel, dort schaltet `weather.gd` Regen und Böen ab.
- Kulissen: `alps_props.gd` (erbt von `coast_props.gd`), Bewegtes in `alps_life.gd` (Seilbahn, Wasserfälle). Tunnel, Brücke und Mauer folgen der Straße in Stücken von 4 bis 6 m.
- Weiche Übergänge: Das Gelände richtet sich nach der nächsten Stelle der Straße. Damit es neben Kehren und Tunneln keine Wand gibt, mischt `_spread_zones()` Tal, Hang, Wand, See und Stufen einmal vorab in ein Raster (`CELL`). `_mixed()` nimmt bis 16 m neben der Straße die eigene Zone, ab 40 m nur das Raster. Neue Werte, die weit neben der Straße wirken, müssen auch darüber laufen. Auf grauem Fels wächst nichts: `bare(p, q)` = wie grau der Boden ist, `on_wall()` = über `BARE`. Jede Pflanze im Gebirge muss vorher durch `Landscape.grows()` (nah) oder `grows_far()` (grobes Netz).
- Hang am Abgrund: `_terrace()` legt Felsstufen (`STEP_H`) mit Absätzen an, mal steil, mal sanft (`_form`); nur an der Staumauer (`flat`) geht es senkrecht hinunter. Den Bewuchs setzt `_overgrow()` in `alps_props.gd`, erst ab 14 m neben der Straße kommen dort Bäume.
- Tunnelportal: `_portal()` mauert Bogen (`RING` = Querschnitt der Röhre), Wand und Flügelmauern, `_cap_y()` ist die Höhe des Berges darüber. Im Winter hängen Eiszapfen, sonst wächst Efeu.
- Tunnelhall: `alps_life.gd` legt einen `AudioEffectReverb` auf den Bus SFX, nur solange das Auto unter Fels ist, und nimmt ihn danach wieder weg. `weather.gd` macht dort auch das Regengeräusch leiser.
- Erzeugt werden die Etappen in `alps_stages.gd`. `serpentines()` legt Kehren übereinander, `check()` erlaubt dort kleinere Abstände. Für `KINDS` gilt derselbe Namensraum wie bei der Küste.
- Winter im Gebirge: Schnee überall (`coast.white`), Schotter wird zu `gravel_snow`, Matsch zu `mud_snow`.
- Richtzeiten: `pace.gd` mal 0,992, derselbe Faktor wie an der Küste. Ein Testfahrer kam hier wie dort auf das 1,035-fache der Rechnung.

## Norden

- Etappen im Norden haben `north = true` und zusätzlich `alps` {side, floor} und `zones`, denn `scripts/track/north.gd` erbt von `alps.gd`. Es ersetzt die Zonen (`NORTH`) und kennt drei weitere Felder: `icy` (Eis statt Schnee, eben bis `LAKE_FROM`), `blue` (Fels ist Gletschereis), `black` (Lava). Sie laufen über `more_mixed` in dasselbe weiche Raster wie im Gebirge. Abstürzen kann man hier nicht (`sunk()` ist immer falsch).
- Untergründe `ice` und `ash` stehen wie an der Küste als fünfter Wert im `layout`. Neben der Straße ist der Boden `snow_deep`.
- Wetter nur im Norden, siehe `Stages.NORTH`: `klar`, `abend`, `polar` (Nacht mit Polarlicht), `wehen` (Schneetreiben mit Böen). Dabei ist immer `snowy`.
- Kulissen: `north_props.gd`, Bewegtes in `north_life.gd`. Dampf und Rauch über `add_steam()`, Polarlicht und Sterne über `add_aurora()` (`aurora.gdshader` zeichnet sie immer hinter die Berge). In den Eishöhlen (Zone `eistor`) gilt `roofed()`, dort hallt es und es schneit nicht.
- Erzeugt werden die Etappen in `north_stages.gd`. Die Eisrunde ist ein Rundkurs von Hand (`LAP`) wie die Hafenrunde. `KINDS` teilt sich den Namensraum mit Küste und Gebirge, die Kennungen in `CareerStages.LIST` müssen ebenfalls einmalig sein.
- Richtzeiten: Auf schnellem Schnee rechnet `pace.gd` zu optimistisch. Die Werte im Norden stammen deshalb aus Fahrten eines Testfahrers mit dem jeweils besseren Reifen, geteilt durch 0,975 (Schnee-Etappen im Gebirge: 0,966), `polar` mal 1,02, `wehen` mal 1,03.

## Wüste

- Etappen in der Wüste haben `desert = true` und zusätzlich `alps` {side, floor} und `zones`; `scripts/track/desert.gd` erbt von `alps.gd`. Zonen siehe `DESERT`, eigene Felder: `dunes` (Höhe der Dünen), `red` (Fels), `pale` (Salz), `lush` (Grün). Die allgemeinen Hügel aus `landscape.gd` rechnet `shape()` in den Dünen wieder heraus, sonst werden sie schroff.
- Untergründe `piste`, `fels` und `salz` stehen als fünfter Wert im `layout`. Neben der Straße entscheidet `kind_at()` je Rasterzelle: `tiefsand`, `fels`, `salz`, `piste` oder `sand` (`GROUND`). Dafür teilen `track_builder.gd` und `landscape.gd` ihr Gelände in der Wüste nach Untergrund in eigene Körper.
- Wetter nur in der Wüste, siehe `Stages.DESERT`: `hitze`, `abendrot`, `sternnacht`, `sandsturm`, `nachtsturm`. `nachtsturm` ändert unterwegs den Himmel nach dem Anteil der Strecke (`DAWN` in `weather.gd`); Sterne und Sturm hängen ebenfalls daran.
- Kulissen: `desert_props.gd`, Bewegtes in `desert_life.gd` (Lagerfeuer, Staubteufel, Luftspiegelung, Sterne). Weiter als `EDGE` neben der Mitte gilt `sunk()`, dort endet das befahrbare Gelände.
- **Freie Fahrt:** `free = true` und `waypoints` (Lauflängen). `_build_road()` baut dann keine Fahrbahn; die Mittellinie bleibt als Talsohle aus fester Piste (`FIRM`) und für Fortschritt und Zwischenzeiten. Wegpunkte stehen in `track.gates`, `checkpoints.gd` zählt sie nach Abstand (`REACH`), `is_open()` fragt danach. Solange einer fehlt, ist `StageTimer.locked` wahr und das Ziel zählt nicht. Den Pfeil dorthin zeichnet `_paint_compass()` in `hud.gd` mit den Formen aus `notes_display.gd`. `main.gd` merkt sich mit `_trail` die letzten sicheren Stellen zum Zurücksetzen; Tests, die über die Strecke springen, müssen `_trail` leeren. Es gibt keine Ansagen, das HUD zeigt den Kompass.
- Erzeugt werden die Etappen in `desert_stages.gd`. `detour()` ist der Bogen um eine Düne; sein Umweg und der Rollwiderstand von `tiefsand` sind so abgestimmt, dass der gerade Weg nur sauber gefahren schneller ist.
- Richtzeiten: Fahrten eines Testfahrers im Falken mit Schotterreifen, geteilt durch 0,985 (derselbe Wert wie auf trockenen Etappen in Heimat, Küste und Gebirge). `sternnacht` mal 1,01, `sandsturm` mal 1,03, `nachtsturm` mal 1,015.

## Drift-Modus

- Rennstrecken stehen in `scripts/track/drift_tracks.gd` (`LIST`, Kennungen beginnen mit `d_`). `data()` schließt die Runde über die beiden Geraden mit Länge null, hängt `LAPS` Runden aneinander und legt `corners` an: `apex` (Scheitel), `from`/`to` (Driftzone), `wall` (Reifenstapel), `side` (+1: außen ist rechts).
- Eine Etappe mit `circuit` hat eine feste Breite (`width`), `lap_end = INF` (keine Weiche zum Ziel) und keinen Streckenrand der Rallye: Tore, Zuschauer, Kegel und Tribünen baut `scripts/track/circuit.gd`, aufgerufen aus `landscape.gd` (`build_near()`).
- Kulisse und Farben kommen aus `circuit_<kind>.gd` (`kirsche`, `rundkurs`, `hafen`), die von `circuit.gd` erben: `_setup()` für Farben und Abstände (`tires_at`, `rail_at`), `_scenery()`, `_plants()`, dazu bei Bedarf `shape()` und `hills()` fürs Gelände, `floor_tex()` für den Boden und `grove()` für den fernen Wald. `apron` = so viel ebene Fläche liegt neben der Fahrbahn (Kiesbett, Kai).
- Wetter nur für Rennstrecken: `kirschabend`, `hafennacht`; der Rundkurs fährt bei `sommer`.
- Start und Ziel sind dieselbe Linie. `checkpoints.gd` hält `StageTimer.locked`, bis die letzte Runde fast vorbei ist.
- `scripts/core/drift.gd` (Gruppe `drift_score`) zählt die Punkte, gespeichert in `user://drift.json`. `main.gd` hängt den Zähler nur auf diesen Strecken an, setzt `Drift.KIT`, schaltet Schaden ab und lässt den Beifahrer weg; `Rally.off_board()` hält Ghosts und Bestenliste heraus.
- Drehen: `drift.gd` zählt die Drehung der Nase gegenüber der Strecke (`turned`). Über `SPIN_ANGLE` gilt `spinning`; bei `FULL_TURN` gibt es den 360, bleibt das Auto verdreht stehen, zahlt `_pay_spin()` ohne Faktor aus. `lose()` macht das auch, wenn das Auto sich schon überdreht hatte (`_over_t`).
- Anzeige: `scripts/ui/drift_hud.gd` ersetzt im HUD Zeit, Fortschritt und Schaden. Menüseiten `DRIFT` und `DRIFT_END`: `scripts/ui/drift_pages.gd`.
- Autos mit `drift: true` in `Kit.CARS` erscheinen nicht in der Garage. Der D36 kommt aus `tools/build_d36.gd`, sein Innenraum aus `tools/cockpits/d36.gd`. Qualm und Spuren: `scripts/car/tire_fx.gd`.
- Langsame Fahrt des D36: `steer_slip_limit_deg` begrenzt den Einschlag auf das, was die Vorderräder noch umsetzen, `slow_rear_grip` hält das Heck ohne Gas fest, `slow_slide_damping` beruhigt den Driftwinkel. Alle drei gelten bis 55 km/h ganz und ab 85 km/h nicht mehr (`slow_kmh`); bei den anderen Autos stehen sie auf 0.
- Liegt das Auto im Drift-Modus auf dem Dach, setzt `main.gd` es nach `ROOF_TIME` zurück.
- Neue Strecke prüfen: Stücke mit mehr als 150 m Radius sollen höchstens rund 35 m lang sein, sonst reißt der Drift ab.
