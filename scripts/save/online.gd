extends Node
## Online-Bestenliste: Konto mit Name und Passwort, Hochladen, Abrufen. Server: server/server.py.
##
## Hängt unter /root und übersteht so den Szenenwechsel (Online.of(tree)). Ohne Adresse in
## SERVER_URL ist alles Online ausgeblendet; ohne Anmeldung (key leer) wird nichts gesendet.
## user://online.json: Name, Schlüssel, eingereichte Bestzeiten. Der Schlüssel hält diesen PC
## angemeldet; das Passwort wird nie gespeichert.
## user://online_queue.json: Bestzeiten, die noch hochgeladen werden müssen.

signal submitted(stage: String, place: int, total: int)
signal board_loaded(stage: String)

const GhostRun := preload("res://scripts/ghost/ghost_run.gd")

const SERVER_URL := "https://rallye.zusius.de"   ## ohne / am Ende; leer = Online ausgeblendet
const NODE_NAME := "Online"
const PASSWORD_MIN := 8
const PASSWORD_MAX := 24            ## so viele Punkte passen auf die Eingabeseite, der Server erlaubt mehr
const RETRY_SEC := 60.0
const TIMEOUT_SEC := 12.0
const MAX_SAMPLES := 30000          ## rund 16 Minuten Fahrt, mehr nimmt der Server nicht an
const ERROR_TEXTS := {
	"offline": "KEINE VERBINDUNG", "name_taken": "NAME IST VERGEBEN", "bad_name": "NAME BRAUCHT 2 ZEICHEN",
	"bad_login": "NAME ODER PASSWORT FALSCH", "bad_password": "NIMM EIN ANDERES PASSWORT",
	"slow_down": "ZU VIELE VERSUCHE", "bad_key": "BITTE NEU ANMELDEN", "bad_stage": "NOCH NICHT AUF DEM SERVER",
}

static var url := SERVER_URL
static var path := "user://online.json"
static var queue_path := "user://online_queue.json"

var player := ""
var key := ""
var has_password := true            ## false = Konto aus Testversion 2, das noch keins hat
var _new_key := ""                 ## schon gespeichert, bevor die Anmeldung rausgeht
var sent := {}                      ## Kennung -> beste eingereichte Zeit in ms, beim Driften siehe rank()
var queue := {}                     ## Kennung -> Lauf, der noch hoch muss
var boards := {}                    ## Kennung -> Antwort des Servers, bei Fehler {"error": ...}
var ghosts := {}                    ## Kennung/Name -> {time_ms, run}, schon geladene Ghosts anderer
var lost := false                   ## Server kennt den Schlüssel nicht mehr: neu anmelden
var _unknown := {}                  ## Strecken, die der Server noch nicht kennt: beim nächsten Start noch mal versuchen
var _sending := ""
var _retry := 0.0


static func of(tree: SceneTree) -> Node:
	var n := tree.root.get_node_or_null(NODE_NAME)
	if n == null and tree.has_meta(NODE_NAME):
		n = tree.get_meta(NODE_NAME)   # angelegt, aber noch nicht im Baum
	if n == null:
		n = (load("res://scripts/save/online.gd") as GDScript).new()
		n.name = NODE_NAME
		n.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.set_meta(NODE_NAME, n)
		tree.root.add_child.call_deferred(n)
	return n


static func available() -> bool:
	return url != ""


static func error_text(error: String) -> String:
	return ERROR_TEXTS.get(error, "FEHLER AUF DEM SERVER")


func joined() -> bool:
	return available() and key != ""


func _init() -> void:
	var d := _read(path)
	player = str(d.get("player", ""))
	key = str(d.get("key", ""))
	has_password = d.get("password", key == "") == true
	_new_key = str(d.get("new_key", ""))
	if typeof(d.get("sent")) == TYPE_DICTIONARY:
		sent = d.sent
	queue = _read(queue_path)


func _process(delta: float) -> void:
	if _retry > 0.0:
		_retry -= delta
		if _retry <= 0.0:
			flush()


# --- Anmeldung: done(error) mit "" = geklappt ------------------------------------

func join(done: Callable, player_name: String, password: String) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/register", {"name": player_name, "password": password, "key": _prepare_key()}, func(status: int, d: Dictionary) -> void:
		if status == 200:
			_sign_in(d)
		done.call(_error(status, d)))


func login(done: Callable, player_name: String, password: String) -> void:
	_new_key = ""   # ein alter Versuch kann schon zu einem anderen Namen gehören
	_send(HTTPClient.METHOD_POST, "/v1/login", {"name": player_name, "password": password, "key": _prepare_key()}, func(status: int, d: Dictionary) -> void:
		if status == 200:
			_sign_in(d)
		done.call(_error(status, d)))


## Alle anderen PCs müssen sich danach neu anmelden.
func set_password(done: Callable, password: String) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/password", {"password": password}, func(status: int, d: Dictionary) -> void:
		if status == 200:
			has_password = true
			_save()
		elif status == 401:
			_sign_out_lost()
		done.call(_error(status, d)))


## Meldet nur diesen PC ab. Name und Zeiten bleiben auf dem Server.
func logout(done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/logout", {}, func(status: int, d: Dictionary) -> void:
		if status in [200, 401]:
			_forget()
		done.call("" if status == 401 else _error(status, d)))


func rename(done: Callable, player_name: String) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/name", {"name": player_name}, func(status: int, d: Dictionary) -> void:
		if status == 200:
			player = d.name
			_save()
		done.call(_error(status, d)))


## Der Server hat den Namen freigegeben (lange ohne Zeit) der Betreiber hat ihn gelöscht
## oder das Passwort wurde auf einem anderen PC geändert. Wartende Läufe bleiben bis zur neuen Anmeldung.
func _sign_out_lost() -> void:
	if key == "":
		return
	key = ""
	sent = {}
	lost = true
	_save()


## Löscht Name, Zeiten und Ghosts auf dem Server und die Anmeldung hier.
func remove(done: Callable) -> void:
	_send(HTTPClient.METHOD_POST, "/v1/delete", {}, func(status: int, d: Dictionary) -> void:
		if status in [200, 401]:
			_forget()
		done.call("" if status == 401 else _error(status, d)))


## Der Schlüssel entsteht hier und wird vor dem Senden gespeichert: Geht die Antwort verloren,
## gelingt die Anmeldung beim nächsten Versuch mit demselben Schlüssel.
func _prepare_key() -> String:
	if _new_key == "":
		_new_key = Crypto.new().generate_random_bytes(32).hex_encode()
		_save()
	return _new_key


func _forget() -> void:
	_new_key = ""
	_sign_in({"name": "", "password": true})


func _sign_in(d: Dictionary) -> void:
	if d.name != player:
		queue = {}   # die wartenden Läufe gehören jemand anderem
	player = d.name
	key = _new_key
	_new_key = ""
	lost = false
	has_password = d.get("password", false) == true
	sent = {}
	boards = {}
	_save()
	_save_queue()


# --- Zeiten ----------------------------------------------------------------------

## Kleiner ist besser: die Zeit in ms, beim Driften die Punkte mit Minus davor
static func rank(d: Dictionary) -> int:
	return -int(d.points) if d.has("points") else int(d.get("time_ms", 0))


## Reicht einen Lauf ein, wenn er besser ist als alles bisher Eingereichte.
func submit(stage: String, entry: Dictionary, ghost: Dictionary = {}) -> void:
	if not joined():
		return
	var ms := rank(entry)
	if ghost.has("samples") and ghost.samples.size() > MAX_SAMPLES:
		return   # Der Server bricht so einen Upload ab, das sähe aus wie „keine Verbindung“ und käme endlos wieder
	if sent.has(stage) and int(sent[stage]) <= ms or queue.has(stage) and rank(queue[stage]) <= ms:
		return
	var run := {"stage": stage, "time_ms": int(entry.time_ms), "penalty_ms": int(entry.get("penalty_ms", 0)), "assisted": entry.assisted}
	if entry.has("points"):
		run["points"] = int(entry.points)
	elif entry.has("legs"):
		run["legs"] = entry.legs
		run["service_ms"] = entry.service_ms
	else:
		run["ghost"] = {"ticks": ghost.ticks, "samples": ghost.samples}
	queue[stage] = run
	_save_queue()
	flush()


## Schickt den nächsten wartenden Lauf; einer nach dem anderen.
func flush() -> void:
	var ready_runs := queue.keys().filter(func(s: String) -> bool: return not _unknown.has(s))
	if _sending != "" or ready_runs.is_empty() or not joined():
		return
	_retry = 0.0
	var stage: String = ready_runs[0]
	var run: Dictionary = queue[stage]
	var with_key := key
	_sending = stage
	_send(HTTPClient.METHOD_POST, "/v1/runs", run, func(status: int, d: Dictionary) -> void:
		_sending = ""
		if with_key != key:
			return   # inzwischen anders angemeldet
		if status == 400 and d.get("error", "") == "bad_stage":
			_unknown[stage] = true   # neue Strecke, der Server ist noch älter: aufheben
			flush()
		elif status in [200, 400, 413]:
			# 400, 413: Der Server will diesen Lauf nie (z. B. Tag vorbei, zu groß), also nicht weiter versuchen
			if queue.has(stage) and rank(queue[stage]) == rank(run):
				queue.erase(stage)
				_save_queue()
			if status == 200:
				sent[stage] = rank(d)
				boards.erase(stage)
				_save()
				submitted.emit(stage, int(d.place), int(d.total))
			else:
				push_warning("Online: Lauf auf %s abgelehnt (%s)" % [stage, d.get("error", "")])
			flush()
		elif status == 401:
			_sign_out_lost()
		else:
			# Hinten anstellen: Ein Lauf, an dem der Server scheitert, darf die anderen nicht aufhalten
			if queue.has(stage):
				var again: Dictionary = queue[stage]
				queue.erase(stage)
				queue[stage] = again
			_retry = RETRY_SEC)


func load_board(stage: String) -> void:
	if not joined():
		return
	_send(HTTPClient.METHOD_GET, "/v1/board?stage=" + stage.uri_encode(), {}, func(status: int, d: Dictionary) -> void:
		if status == 401:
			_sign_out_lost()
		boards[stage] = d if status == 200 else {"error": _error(status, d)}
		board_loaded.emit(stage))


## Holt den Ghost zu einem Eintrag der Bestenliste. done(run), null = gibt es nicht (mehr).
func load_ghost(stage: String, entry: Dictionary, done: Callable) -> void:
	var id := "%s/%s" % [stage, entry.name]
	var ms := int(entry.time_ms)
	if ghosts.has(id) and ghosts[id].time_ms == ms:
		done.call(ghosts[id].run)
		return
	if not joined():
		done.call(null)
		return
	var http := _http(3000000)
	http.request_completed.connect(func(result: int, status: int, _h: PackedStringArray, raw: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or status != 200:
			done.call(null)
			return
		# Auspacken im Nebenthread, sonst ruckelt es beim Fahren
		var task := [0]
		task[0] = WorkerThreadPool.add_task(func() -> void:
			var d: Variant = JSON.parse_string(raw.get_string_from_utf8())
			var run: GhostRun = GhostRun.new((d as Dictionary).merged({"time_ms": ms}, true)) if typeof(d) == TYPE_DICTIONARY else null
			(func() -> void:
				WorkerThreadPool.wait_for_task_completion(task[0])
				# Passt die Spur nicht zur Zeit, war der Lauf inzwischen ein anderer
				var fits: bool = run != null and run.count() > 1 and absf(run.ticks * 1000.0 / 120.0 + float(entry.get("penalty_ms", 0)) - ms) < 50.0
				if fits:
					ghosts[id] = {"time_ms": ms, "run": run}
				done.call(run if fits else null)).call_deferred()))
	if http.request("%s/v1/ghost?stage=%s&name=%s" % [url, stage.uri_encode(), str(entry.name).uri_encode()],
			["Authorization: Bearer " + key]) != OK:
		http.queue_free()
		done.call(null)


# --- intern ----------------------------------------------------------------------

func _error(status: int, d: Dictionary) -> String:
	return "" if status == 200 else ("offline" if status == 0 else str(d.get("error", "server")))


func _http(limit: int) -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	http.use_threads = true
	http.max_redirects = 0
	http.body_size_limit = limit
	add_child(http)
	return http


## done(status, antwort); status 0 = nicht erreicht
func _send(method: HTTPClient.Method, route: String, data: Dictionary, done: Callable) -> void:
	if not is_inside_tree():
		await ready
	var http := _http(200000)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if key != "":
		headers.append("Authorization: Bearer " + key)
	var body := PackedByteArray()
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Encoding: gzip")
		body = JSON.stringify(data).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	http.request_completed.connect(func(result: int, status: int, _h: PackedStringArray, raw: PackedByteArray) -> void:
		http.queue_free()
		var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and not raw.is_empty() else null
		if typeof(parsed) == TYPE_DICTIONARY:
			done.call(status, parsed)
		else:
			done.call(0 if status != 401 else 401, {}))
	if http.request_raw(url + route, headers, method, body) != OK:
		http.queue_free()
		done.call(0, {})


static func _read(file: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return v if typeof(v) == TYPE_DICTIONARY else {}


func _save() -> void:
	Leaderboard.write_json_atomic(path, {"player": player, "key": key, "password": has_password, "sent": sent, "new_key": _new_key}, "\t")


func _save_queue() -> void:
	Leaderboard.write_json_atomic(queue_path, queue)
