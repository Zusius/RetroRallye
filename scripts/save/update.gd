extends Node
## Hinweis auf neue Versionen: fragt einmal je Spielstart bei GitHub nach der neuesten. Über den Spieler wird nichts
## gesendet, heruntergeladen wird nichts; die Seite UPDATE im Hauptmenü öffnet nur den Browser. Ohne Verbindung
## passiert nichts. Aus dem Editor heraus (auch in Tests) bleibt die Anfrage aus.

signal found

const LATEST := "https://api.github.com/repos/Zusius/RetroRallye/releases/latest"
const PAGE := "https://github.com/Zusius/RetroRallye/releases/latest"
const NO_TEST := 9999              ## fertige Version ohne "-test": neuer als jede Testversion davor

static var url := "" if OS.has_feature("editor") else LATEST
static var latest := []            ## neueste Version, leer = unbekannt oder keine neuere
static var _asked := false


static func own() -> Array:
	return parse(str(ProjectSettings.get_setting("application/config/version", "")))


## "v0.2-test11" -> [0, 2, 11], leer = nicht zu verstehen
static func parse(tag: String) -> Array:
	var re := RegEx.create_from_string("^v?(\\d{1,4})\\.(\\d{1,4})(?:-test(\\d{1,4}))?$")
	var m := re.search(tag.strip_edges())
	return [int(m.get_string(1)), int(m.get_string(2)), int(m.get_string(3)) if m.get_string(3) != "" else NO_TEST] if m else []


static func label(v: Array) -> String:
	if v.is_empty():
		return ""
	return "VERSION %d.%d" % [v[0], v[1]] if v[2] == NO_TEST else "TESTVERSION %d" % v[2]


func _ready() -> void:
	if _asked or url == "" or own().is_empty():
		return
	_asked = true
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.use_threads = true
	http.body_size_limit = 200000
	add_child(http)
	http.request_completed.connect(func(result: int, status: int, _h: PackedStringArray, raw: PackedByteArray) -> void:
		http.queue_free()
		if result == HTTPRequest.RESULT_SUCCESS and status == 200:
			_answer(JSON.parse_string(raw.get_string_from_utf8())))
	if http.request(url, ["Accept: application/vnd.github+json"]) != OK:
		http.queue_free()


func _answer(d: Variant) -> void:
	var there := parse(str(d.get("tag_name", ""))) if d is Dictionary else []
	if not there.is_empty() and there > own():
		latest = there
		found.emit()
