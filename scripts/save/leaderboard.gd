class_name Leaderboard
extends RefCounted
## Lokale Bestenliste (GDD 9.1) in einem online-tauglichen JSON-Format.
##
## Datei (Standard user://leaderboard.json):
## {
##   "format": 1, "game_version": "0.2-proto",
##   "stages": {
##     "test_track": { "entries": [
##       { "id": "...", "name": "Spieler", "time_ms": 128345, "penalty_ms": 5000,
##         "date": "2026-12-28T14:03:11Z", "assists": {"steering": 0.15, "traction": 0.3},
##         "assisted": true, "ghost": "ghosts/test_track_<id>.json", "game_version": "0.2-proto" } ] } }
## }
## time_ms ist die Gesamtzeit inkl. Strafen (Sortierschluessel), penalty_ms der Strafanteil.
## Ghost-Dateien liegen relativ zur Bestenliste unter ghosts/ (Format siehe GhostSystem).
## Je Etappe werden MAX_ENTRIES Eintraege behalten, Ghosts nur fuer die besten GHOST_KEEP.
## Schreiben atomar (.tmp -> umbenennen), Lesen fehlertolerant (kaputt -> .bak, neu anfangen).

const FORMAT := 1
const GAME_VERSION := "0.2-proto"
const MAX_ENTRIES := 10
const GHOST_KEEP := 3
const GHOST_SUBDIR := "ghosts"

var path: String = "user://leaderboard.json"
var data: Dictionary = {}
## Letzte Warnung beim Laden (z. B. "kaputt, gesichert als ...bak"), leer = alles gut.
var last_load_warning: String = ""


func _init(file_path: String = "user://leaderboard.json") -> void:
	path = file_path
	data = _empty()


# --- Laden / Speichern ------------------------------------------------------

func load_file() -> void:
	last_load_warning = ""
	data = _empty()
	if not FileAccess.file_exists(path):
		return
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = null
	if text.strip_edges() != "":
		var json := JSON.new()
		if json.parse(text) == OK:
			parsed = json.data
	if not _valid_root(parsed):
		_backup_broken()
		return
	data = parsed
	# Eintraege normalisieren und kaputte einzeln verwerfen.
	var stages: Dictionary = data["stages"]
	for sid in stages.keys():
		var st: Variant = stages[sid]
		if typeof(st) != TYPE_DICTIONARY or typeof(st.get("entries")) != TYPE_ARRAY:
			stages[sid] = {"entries": []}
			continue
		var clean: Array = []
		for e in st["entries"]:
			if typeof(e) == TYPE_DICTIONARY and e.has("time_ms") and typeof(e["time_ms"]) in [TYPE_INT, TYPE_FLOAT]:
				e["time_ms"] = int(e["time_ms"])
				e["penalty_ms"] = int(e.get("penalty_ms", 0))
				clean.append(e)
		_sort(clean)
		st["entries"] = clean


func save_file() -> bool:
	data["format"] = FORMAT
	data["game_version"] = GAME_VERSION
	return write_json_atomic(path, data, "\t")


# --- Abfragen ---------------------------------------------------------------

func get_entries(stage_id: String) -> Array:
	var stages: Dictionary = data.get("stages", {})
	if not stages.has(stage_id):
		return []
	return stages[stage_id].get("entries", [])


func best_entry(stage_id: String) -> Dictionary:
	var e := get_entries(stage_id)
	return e[0] if e.size() > 0 else {}


## Platz (1-basiert) einer Zeit, wenn sie jetzt eingetragen wuerde.
func place_for(stage_id: String, time_ms: int) -> int:
	var p := 1
	for e in get_entries(stage_id):
		if int(e["time_ms"]) <= time_ms:
			p += 1
	return p


## Ghost-Daten des besten Eintrags mit vorhandener Ghost-Datei ({} wenn keiner).
func best_ghost(stage_id: String) -> Dictionary:
	for e in get_entries(stage_id):
		var rel: String = str(e.get("ghost", ""))
		if rel == "":
			continue
		var g := load_ghost(rel, stage_id)
		if not g.is_empty():
			return g
	return {}


func ghost_dir() -> String:
	return path.get_base_dir().path_join(GHOST_SUBDIR)


func ghost_abs(rel: String) -> String:
	return path.get_base_dir().path_join(rel)


func load_ghost(rel: String, stage_id: String = "") -> Dictionary:
	var p := ghost_abs(rel)
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK:
		return {}
	var g: Variant = json.data
	if typeof(g) != TYPE_DICTIONARY or int(g.get("format", 0)) != FORMAT:
		return {}
	if stage_id != "" and str(g.get("stage_id", "")) != stage_id:
		return {}
	if typeof(g.get("samples")) != TYPE_ARRAY or (g["samples"] as Array).is_empty():
		return {}
	return g


# --- Eintragen --------------------------------------------------------------

## Traegt einen Lauf ein. entry braucht mind. time_ms; fehlende Felder werden ergaenzt.
## ghost (optional) wird gespeichert, wenn der Lauf unter die besten GHOST_KEEP kommt.
## Rueckgabe: Platz 1..MAX_ENTRIES, 0 = nicht in der Liste. Speichert sofort.
func add_entry(stage_id: String, entry: Dictionary, ghost: Dictionary = {}) -> int:
	var e := entry.duplicate(true)
	if not e.has("id"):
		e["id"] = make_id()
	e["time_ms"] = int(e.get("time_ms", 0))
	e["penalty_ms"] = int(e.get("penalty_ms", 0))
	if not e.has("name"):
		e["name"] = "Spieler"
	if not e.has("date"):
		e["date"] = now_iso()
	if not e.has("game_version"):
		e["game_version"] = GAME_VERSION
	e["ghost"] = ""

	var stages: Dictionary = data["stages"]
	if not stages.has(stage_id):
		stages[stage_id] = {"entries": []}
	var list: Array = stages[stage_id]["entries"]
	list.append(e)
	_sort(list)
	var place := list.find(e) + 1
	if place > MAX_ENTRIES:
		list.resize(MAX_ENTRIES)
		return 0
	if list.size() > MAX_ENTRIES:
		list.resize(MAX_ENTRIES)

	# Ghost zuerst schreiben, dann die Liste -> nie ein Verweis auf eine fehlende Datei.
	if place <= GHOST_KEEP and not ghost.is_empty():
		var rel := GHOST_SUBDIR + "/" + _safe(stage_id) + "_" + str(e["id"]) + ".json"
		var g := ghost.duplicate()
		g["format"] = FORMAT
		g["game_version"] = GAME_VERSION
		g["stage_id"] = stage_id
		g["entry_id"] = e["id"]
		g["time_ms"] = e["time_ms"]
		DirAccess.make_dir_recursive_absolute(ghost_dir())
		if write_json_atomic(ghost_abs(rel), g):
			e["ghost"] = rel
	# Ghosts ab Platz GHOST_KEEP+1 nicht mehr referenzieren.
	for i in range(GHOST_KEEP, list.size()):
		list[i]["ghost"] = ""
	save_file()
	cleanup_ghosts()
	return place


## Verwirft die Ghosts einer Etappe, die niemand mehr fahren kann (vergangene Tagesstrecken).
func drop_ghosts(stage_ids: Array) -> void:
	var changed := false
	for sid: String in stage_ids:
		for e in get_entries(sid):
			if str(e.get("ghost", "")) != "":
				e["ghost"] = ""
				changed = true
	if changed:
		save_file()
		cleanup_ghosts()


## Loescht Ghost-Dateien, auf die kein Eintrag (irgendeiner Etappe) mehr verweist.
func cleanup_ghosts() -> void:
	var dir := DirAccess.open(ghost_dir())
	if dir == null:
		return
	var used := {}
	for sid in data["stages"].keys():
		for e in get_entries(sid):
			var rel := str(e.get("ghost", ""))
			if rel != "":
				used[rel.get_file()] = true
	for f in dir.get_files():
		if f.ends_with(".json") and not used.has(f):
			dir.remove(f)
		elif f.ends_with(".tmp"):
			dir.remove(f)


# --- Hilfen -----------------------------------------------------------------

static func write_json_atomic(file_path: String, value: Variant, indent: String = "") -> bool:
	var tmp := file_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Leaderboard: kann %s nicht schreiben (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(value, indent, false))
	f.close()
	var err := DirAccess.rename_absolute(tmp, file_path)
	if err != OK:
		# Fallback, falls das Umbenennen auf eine vorhandene Datei scheitert.
		DirAccess.remove_absolute(file_path)
		err = DirAccess.rename_absolute(tmp, file_path)
	if err != OK:
		push_warning("Leaderboard: Umbenennen %s fehlgeschlagen (%s)" % [tmp, error_string(err)])
		return false
	return true


static func make_id() -> String:
	# UUID-v4-artig, ausreichend fuer lokale Eindeutigkeit.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var b := PackedByteArray()
	for i in 16:
		b.append(rng.randi() & 0xff)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]


static func now_iso() -> String:
	return Time.get_datetime_string_from_system(true, false) + "Z"


static func format_ms(ms: int) -> String:
	if ms < 0:
		return "--:--.--"
	var cs := ms / 10
	return "%02d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


func _empty() -> Dictionary:
	return {"format": FORMAT, "game_version": GAME_VERSION, "stages": {}}


func _valid_root(v: Variant) -> bool:
	return typeof(v) == TYPE_DICTIONARY and v.has("stages") and typeof(v["stages"]) == TYPE_DICTIONARY \
			and int(v.get("format", 0)) >= 1


func _backup_broken() -> void:
	var bak := path + ".bak"
	DirAccess.remove_absolute(bak)
	DirAccess.rename_absolute(path, bak)
	last_load_warning = "Bestenliste unlesbar, gesichert als " + bak
	push_warning("Leaderboard: " + last_load_warning)


static func _sort(list: Array) -> void:
	list.sort_custom(func(a, b):
		if int(a["time_ms"]) != int(b["time_ms"]):
			return int(a["time_ms"]) < int(b["time_ms"])
		return str(a.get("date", "")) < str(b.get("date", "")))


static func _safe(s: String) -> String:
	var out := ""
	for c in s.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return out
