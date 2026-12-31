extends RefCounted
## Spieleinstellungen (user://settings.cfg). Spielername, Lautstaerken je Audio-Bus, Playlists und Fahrhilfen.
## Stufe 7 entspricht der Grundmischung aus default_bus_layout.tres bzw. codriver.gd.

const PATH := "user://settings.cfg"
const MAX_LEVEL := 10
const BASE_LEVEL := 7
## Reglername -> Busse
const VOLUMES := {
	"master": ["Master"],
	"engine": ["Engine"],
	"world": ["Surface", "Impacts"],
	"codriver": ["CoDriver"],
	"music": ["Music"],
}

const Controls := preload("res://scripts/core/controls.gd")
const Triggers := preload("res://scripts/core/triggers.gd")
const TRIGGER_NAMES := ["AUS", "LEICHT", "MITTEL", "STARK"]   ## Widerstand der PS5-Trigger
## Wie der Beifahrer ansagt, siehe Codriver.MODES
const CODRIVER_MODES := ["both", "babble", "symbols", "off"]
const CODRIVER_NAMES := ["BEIDES", "NUR STIMME", "NUR SYMBOLE", "AUS"]

## Playlists aus music.gd in der Reihenfolge zum Durchschalten, "" = keine Musik
const PLAYLISTS := ["", "nachtfahrt", "pixel", "eurobeat", "vollgas", "aux"]   ## aux = eigener Player, siehe music.gd
const MUSIC_PLACES := {"menu": "nachtfahrt", "drive": ""}   ## Grundwert je Platz: beim Fahren bleibt es still

## Stufen der Fahrhilfen: aus, leicht, mittel, stark. LEICHT ist das abgestimmte Fahrgefühl.
const ASSIST_NAMES := ["AUS", "LEICHT", "MITTEL", "STARK"]
const ASSIST_BASE := 1
const ASSISTS := {
	"steering": [0.0, 0.15, 0.5, 1.0],
	"traction": [0.0, 0.3, 0.65, 1.0],
}

## Anzeige und Bildschärfe (interne Auflösung der 3D-Welt)
const WINDOW_NAMES := ["FENSTER", "VOLLBILD IM FENSTER", "VOLLBILD"]
const WINDOW_MODES := [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
const PIXEL_NAMES := ["GROB", "MITTEL", "FEIN"]
const PIXEL_SIZES := [Vector2(480, 270), Vector2(640, 360), Vector2(960, 540)]
const PIXEL_BASE := 1
const GHOST_NAMES := ["AUS", "EIGENER", "GEGNER"]
const VIDEO_NAMES := {"window": WINDOW_NAMES, "pixels": PIXEL_NAMES, "ghosts": GHOST_NAMES}

const NAME_MAX := 11               ## so viele Kacheln hat die Bestenliste
const NAME_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ0123456789-"

var player := ""                   ## leer = noch nie eingegeben
var levels := {}
var assists := {}
var codriver := "both"
var music := {}                    ## Platz (menu, drive) -> Playlist
var video := {"window": 0, "pixels": PIXEL_BASE, "ghosts": 2}
var view := 0                      ## zuletzt gewählte Kamera, siehe ChaseCamera.Mode
static var in_background := false  ## Fenster nicht im Vordergrund: kein Ton
static var _base_db := {}          ## statisch: übersteht den Wechsel der Etappe


## Erst aufrufen, wenn alle Busse mit ihrer Grundlautstaerke stehen.
func _init() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)   # fehlt die Datei, gelten die Grundwerte
	for key: String in VOLUMES:
		var raw: Variant = cf.get_value("volume", key, BASE_LEVEL)
		levels[key] = clampi(int(raw), 0, MAX_LEVEL) if (raw is int or raw is float) else BASE_LEVEL
		for bus: String in VOLUMES[key]:
			var i := AudioServer.get_bus_index(bus)
			if i >= 0 and not _base_db.has(bus):
				_base_db[bus] = AudioServer.get_bus_volume_db(i)
		_apply(key)
	player = clean_name(str(cf.get_value("player", "name", "")))
	for key: String in video:
		var top: int = VIDEO_NAMES[key].size() - 1
		var raw: Variant = cf.get_value("video", key, video[key])
		video[key] = clampi(int(raw), 0, top) if (raw is int or raw is float) else video[key]
	var cam: Variant = cf.get_value("video", "view", 0)
	view = clampi(int(cam), 0, 2) if (cam is int or cam is float) else 0
	for key: String in MUSIC_PLACES:
		var raw := str(cf.get_value("music", key, MUSIC_PLACES[key]))
		music[key] = raw if raw in PLAYLISTS else MUSIC_PLACES[key]
	var how := str(cf.get_value("codriver", "mode", "both"))
	codriver = how if how in CODRIVER_MODES else "both"
	Controls.load_from(cf)
	var pull: Variant = cf.get_value("controller", "triggers", Triggers.level)
	Triggers.level = clampi(int(pull), 0, TRIGGER_NAMES.size() - 1) if (pull is int or pull is float) else Triggers.level
	for key: String in ASSISTS:
		var raw: Variant = cf.get_value("assists", key, ASSIST_BASE)
		assists[key] = clampi(int(raw), 0, ASSIST_NAMES.size() - 1) if (raw is int or raw is float) else ASSIST_BASE


## Nur Zeichen, die die Pixelschrift kennt, höchstens NAME_MAX
static func clean_name(s: String) -> String:
	var out := ""
	for c in s.to_upper():
		if c in NAME_CHARS or c == " " and out != "":
			out += c
	return out.left(NAME_MAX).strip_edges()


## Stärke 0..1 für das Auto
func assist(key: String) -> float:
	return ASSISTS[key][assists[key]]


func set_level(key: String, level: int) -> void:
	levels[key] = clampi(level, 0, MAX_LEVEL)
	_apply(key)


func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	for key: String in levels:
		cf.set_value("volume", key, levels[key])
	cf.set_value("player", "name", player)
	for key: String in assists:
		cf.set_value("assists", key, assists[key])
	cf.set_value("video", "view", view)
	cf.set_value("codriver", "mode", codriver)
	Controls.save_to(cf)
	cf.set_value("controller", "triggers", Triggers.level)
	for key: String in music:
		cf.set_value("music", key, music[key])
	for key: String in video:
		cf.set_value("video", key, video[key])
	var err := cf.save(PATH)
	if err != OK:
		push_warning("Einstellungen nicht gespeichert: %s" % error_string(err))


## Fenster oder Vollbild und interne Auflösung übernehmen.
func apply_video(win: Window, view: SubViewportContainer) -> void:
	var size: Vector2 = PIXEL_SIZES[video.pixels]
	view.stretch_shrink = 1
	view.grow_horizontal = Control.GROW_DIRECTION_END
	view.grow_vertical = Control.GROW_DIRECTION_END
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.position = Vector2.ZERO
	view.size = size
	view.scale = Vector2(960.0, 540.0) / size
	if DisplayServer.get_name() == "headless":
		return
	var mode: Window.Mode = WINDOW_MODES[video.window]
	if win.mode == mode or (video.window == 0 and win.mode == Window.MODE_MAXIMIZED):
		return
	win.mode = mode
	if video.window == 0:
		win.size = Vector2i(1280, 720)
		win.move_to_center()


func set_background(on: bool) -> void:
	in_background = on
	_apply("master")


func _apply(key: String) -> void:
	var level: int = levels[key]
	for bus: String in VOLUMES[key]:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		AudioServer.set_bus_mute(i, level == 0 or (key == "master" and in_background))
		if level > 0:
			AudioServer.set_bus_volume_db(i, _base_db[bus] + linear_to_db(float(level) / BASE_LEVEL))
