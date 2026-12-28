extends RefCounted
## Spieleinstellungen (user://settings.cfg). Bisher: Lautstaerken je Audio-Bus.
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

var levels := {}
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


func set_level(key: String, level: int) -> void:
	levels[key] = clampi(level, 0, MAX_LEVEL)
	_apply(key)


func save() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	for key: String in levels:
		cf.set_value("volume", key, levels[key])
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
