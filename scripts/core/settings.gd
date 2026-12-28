extends RefCounted
## Spieleinstellungen (user://settings.cfg). Spielername, Lautstaerken je Audio-Bus und Fahrhilfen.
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
}

## Stufen der Fahrhilfen: aus, leicht, mittel, stark. LEICHT ist das abgestimmte Fahrgefühl.
const ASSIST_NAMES := ["AUS", "LEICHT", "MITTEL", "STARK"]
const ASSIST_BASE := 1
const ASSISTS := {
	"steering": [0.0, 0.15, 0.5, 1.0],
	"traction": [0.0, 0.3, 0.65, 1.0],
}

const NAME_MAX := 11               ## so viele Kacheln hat die Bestenliste
const NAME_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ0123456789-"

var player := ""                   ## leer = noch nie eingegeben
var levels := {}
var assists := {}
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
	var err := cf.save(PATH)
	if err != OK:
		push_warning("Einstellungen nicht gespeichert: %s" % error_string(err))


func _apply(key: String) -> void:
	var level: int = levels[key]
	for bus: String in VOLUMES[key]:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			continue
		AudioServer.set_bus_mute(i, level == 0)
		if level > 0:
			AudioServer.set_bus_volume_db(i, _base_db[bus] + linear_to_db(float(level) / BASE_LEVEL))
