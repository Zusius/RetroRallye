extends Node
## Neue Versionen: fragt einmal je Spielstart bei GitHub nach der neuesten. Über den Spieler wird nichts gesendet, und ohne
## Verbindung passiert nichts. Aus dem Editor heraus (auch in Tests) bleibt die Anfrage aus.
##
## Unter Windows lädt die Seite UPDATE auf Knopfdruck das Setup, vergleicht die Prüfsumme und startet es; dann beendet sich
## das Spiel. Installiert (unins000.exe liegt daneben) läuft es ohne Fragen durch und startet das Spiel wieder, aus der
## ZIP heraus ist es eine normale erste Installation. Unter Linux und ohne Setup bei der Version öffnet sich der Browser.

signal found
signal started                     ## Setup läuft, jetzt das Spiel beenden

enum Step { ASK, LOADING, FAILED }

const LATEST := "https://api.github.com/repos/Zusius/RetroRallye/releases/latest"
const PAGE := "https://github.com/Zusius/RetroRallye/releases/latest"
const SETUP := "GroupP-Setup.exe"
const DOWNLOAD := "https://github.com/Zusius/RetroRallye/releases/download/%s/" + SETUP
const DIR := "user://update"
const MAX_SIZE := 400000000
const STALL := 20.0                ## so lange darf beim Laden nichts ankommen (s)
const NO_TEST := 9999              ## fertige Version ohne "-test": neuer als jede Testversion davor

static var url := "" if OS.has_feature("editor") else LATEST
static var files := DOWNLOAD
static var latest := []            ## neueste Version, leer = unbekannt oder keine neuere
static var tag := ""               ## Name der neuesten Version bei GitHub
static var setup_size := 0
static var setup_sum := ""         ## SHA-256 des Setups, leer = es gibt keins
static var _asked := false

var step := Step.ASK
var _http: HTTPRequest
var _got := 0
var _quiet := 0.0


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


## Kann das Spiel sich selbst aktualisieren?
static func can_install() -> bool:
	return OS.get_name() == "Windows" and setup_sum != ""


## Mit dem Setup installiert? Sonst läuft es aus der entpackten ZIP.
static func installed() -> bool:
	return FileAccess.file_exists(OS.get_executable_path().get_base_dir().path_join("unins000.exe"))


func _ready() -> void:
	_clean()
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
	if there.is_empty() or not there > own():
		return
	latest = there
	tag = str(d.tag_name).strip_edges()
	setup_sum = ""
	for a: Variant in d.get("assets", []) if d.get("assets") is Array else []:
		if a is Dictionary and a.get("name") == SETUP and RegEx.create_from_string("^sha256:[0-9a-f]{64}$").search(str(a.get("digest", ""))):
			setup_size = clampi(int(a.get("size", 0)), 1, MAX_SIZE)
			setup_sum = str(a.digest).trim_prefix("sha256:")
	found.emit()


# --- Setup laden und starten ------------------------------------------------------

## Anteil 0..1, der schon da ist
func progress() -> float:
	return clampf(_got / float(setup_size), 0.0, 1.0)


func install() -> void:
	cancel()
	DirAccess.make_dir_recursive_absolute(DIR)
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_file = DIR.path_join(SETUP)
	_http.body_size_limit = setup_size
	add_child(_http)
	_http.request_completed.connect(func(result: int, status: int, _h: PackedStringArray, _raw: PackedByteArray) -> void:
		_drop()
		if result == HTTPRequest.RESULT_SUCCESS and status == 200 and _start():
			started.emit()
		else:
			_clean()
			step = Step.FAILED)
	step = Step.LOADING if _http.request(files % tag) == OK else Step.FAILED
	_got = 0
	_quiet = 0.0


func cancel() -> void:
	if _http:
		_http.cancel_request()
		_drop()
		_clean()
	step = Step.ASK


func _drop() -> void:
	_http.queue_free()
	_http = null


func _process(delta: float) -> void:
	if step != Step.LOADING or _http == null:
		return
	_quiet = _quiet + delta if _http.get_downloaded_bytes() == _got else 0.0
	_got = _http.get_downloaded_bytes()
	if _quiet > STALL:
		cancel()
		step = Step.FAILED


## Nur starten, was genau so bei GitHub liegt
func _start() -> bool:
	var file := DIR.path_join(SETUP)
	if FileAccess.get_sha256(file) != setup_sum:
		push_warning("Update: Prüfsumme passt nicht")
		return false
	var args := PackedStringArray(["/SILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/update=1"]) if installed() else PackedStringArray()
	return OS.create_process(ProjectSettings.globalize_path(file), args) > 0


## Das Setup vom letzten Mal wegräumen. Läuft es noch, klappt es beim nächsten Start.
static func _clean() -> void:
	if FileAccess.file_exists(DIR.path_join(SETUP)):
		DirAccess.remove_absolute(DIR.path_join(SETUP))
