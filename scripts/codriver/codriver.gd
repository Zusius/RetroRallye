class_name Codriver
extends Node
## Beifahrer (GDD 4.5): erzeugt beim Start die Noten aus der Strecke, sagt sie
## zeitrichtig an (prozedurales Funk-Brabbeln, RadioBabble) und zeigt die
## nächsten zwei als Pixel-Symbole (CanvasLayer "NotesLayer" mit NotesDisplay).
##
## Eigenständige Szene: Strecke, Auto und Zeitmessung werden über die Gruppen
## track, player_car und stage_timer gefunden (auch wenn sie später kommen).
## Position immer über track.project_distance(), damit Zurücksetzen und
## Neustart (stage_timer.run_reset) korrekt funktionieren.
##
## Keine echte Sprache und keine Audiodateien: das Brabbeln wird pro Ansage
## synthetisiert (gecacht) und über den zur Laufzeit angelegten Bus "CoDriver"
## abgespielt.

signal note_called(index: int, text: String, dist_to_entry: float, speed_ms: float)
signal mode_changed(new_mode: String)
## Brabbeln einer Ansage beginnt (bzw. im Modus "symbols" die Ansage selbst).
signal babble_started(index: int, text: String)

const MODES := ["both", "symbols", "babble", "off"]
const MODE_NAMES := {"both": "Stimme und Symbole", "symbols": "nur Symbole", "babble": "nur Stimme", "off": "aus"}
const BUS_NAME := "CoDriver"

## "both" | "symbols" | "babble" | "off" – F4 schaltet zyklisch um.
@export var mode := "both"
## Ansage so viele Sekunden vor dem Kurveneingang (bei aktuellem Tempo) ...
@export var lead_time := 3.0
## ... aber mindestens/höchstens so viele Meter vorher.
@export var min_call_dist := 40.0
@export var max_call_dist := 200.0
## Lautstärke des Brabbelns (dB) auf dem Bus "CoDriver" – unter dem Motor halten.
@export var babble_volume_db := -24.0:
	set(v):
		babble_volume_db = v
		var bi := AudioServer.get_bus_index(BUS_NAME)
		if bi >= 0:
			AudioServer.set_bus_volume_db(bi, v)
## Ansagen im Ausgabefenster protokollieren.
@export var log_calls := true

var notes: Array[Dictionary] = []
## Protokoll für Tests: {index, text, car_d, entry, speed, time}
var call_log: Array[Dictionary] = []

var _track: Node
var _car: Node3D
var _timer: Node
var _announced := {}
var _last_d := -1.0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _hold_first := false          ## Zustand READY: erste Note erst beim Start
var _finish_called := false
var _queue: Array[Dictionary] = []
var _player: AudioStreamPlayer
var _babble_cache := {}           ## Ansagetext -> AudioStreamWAV
var _warm_index := -1
var _display: Control
var _car_d := 0.0


func _ready() -> void:
	add_to_group("codriver")
	_display = get_node_or_null("NotesLayer/NotesDisplay") as Control
	_setup_audio()


# ---------------------------------------------------------------------
# Öffentliche API
# ---------------------------------------------------------------------

## show = false: ohne Meldung im Bild, für die Einstellung aus dem Menü
func set_mode(m: String, show := true) -> void:
	if not MODES.has(m):
		return
	mode = m
	if not _voice_on():
		_queue.clear()
		if _player:
			_player.stop()
	if show and _display and _display.has_method("show_mode"):
		_display.call("show_mode", "BEIFAHRER: " + String(MODE_NAMES[m]).to_upper())
	mode_changed.emit(mode)


func cycle_mode() -> void:
	set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])


## Aktuelle Lauflänge des Autos (m).
func car_distance() -> float:
	return _car_d


## Die nächsten count Noten vor dem Auto (inkl. verketteter), mit Distanz.
func upcoming(count: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if is_instance_valid(_track) and _track.def.has("free"):
		return out   # dort steht der Kompass
	for i in notes.size():
		var nt := notes[i]
		if float(nt.entry) < _car_d - 3.0:
			continue   # Kurveneingang liegt hinter dem Auto
		out.append({"note": nt, "index": i, "dist": float(nt.entry) - _car_d})
		if out.size() >= count:
			break
	return out


func symbols_on() -> bool:
	return mode == "both" or mode == "symbols"


## true, wenn das Funk-Brabbeln im aktuellen Modus zu hören ist.
func has_voice() -> bool:
	return _voice_on()


func voice_name() -> String:
	return "Funk-Brabbeln"


## Synthetisiertes Brabbeln für Note index (gecacht, deterministisch).
func babble_for(index: int) -> AudioStreamWAV:
	var nt: Dictionary = notes[index] if index >= 0 and index < notes.size() else {}
	# Ziel: kurzer Jubel statt nur einer Silbe
	var text: String = nt.get("call", "Ziel!") if index >= 0 else "Ziel, super gemacht!"
	if not _babble_cache.has(text):
		var prof := RadioBabble.profile_for(nt) if index >= 0 else {"urgency": 0.55, "rising": false}
		_babble_cache[text] = RadioBabble.to_wav(RadioBabble.synth(text, prof))
	return _babble_cache[text]


# ---------------------------------------------------------------------
# Ablauf
# ---------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_F4:
		cycle_mode()


func _process(delta: float) -> void:
	_connect()
	if _track == null or _car == null:
		return
	if notes.is_empty():
		var pts: PackedVector3Array = _track.get("points")
		if pts == null or pts.size() < 10:
			return
		notes = Pacenotes.generate(_track)
		_print_notes()
		_reset_state()
		_warm_index = 0
	# Brabbel-Puffer vorab erzeugen, eine Note pro Frame (kein Ruckler beim Abspielen)
	if _warm_index >= 0:
		if _warm_index < notes.size():
			if not notes[_warm_index].chained:
				babble_for(_warm_index)
			_warm_index += 1
		else:
			babble_for(-1)
			_warm_index = -1

	var pos := _car.global_position
	var d: float = _track.project_distance(pos)
	if _last_d < 0.0:
		_last_pos = pos
	var moved := pos.distance_to(_last_pos)
	var v = _car.get("speed_kmh")
	_speed = float(v) / 3.6 if v != null else (moved / maxf(delta, 0.0001))
	# Teleport (Zurücksetzen auf die Strecke / Neustart): nichts nachholen
	if _last_d >= 0.0 and (absf(d - _last_d) > 30.0 or moved > 25.0):
		_on_teleport(d)
	_last_d = d
	_last_pos = pos
	_car_d = d

	var state := _timer_state()
	if state == 2:   # Ziel
		_update_voice(delta)
		return
	if state == 0 and _timer != null:
		_hold_first = true
		_update_voice(delta)
		return

	var call_dist := clampf(_speed * lead_time, min_call_dist, max_call_dist)
	for i in notes.size():
		var nt := notes[i]
		if _announced.has(i):
			continue
		var dist := float(nt.entry) - d
		if nt.chained:
			continue
		if dist < -2.0:
			_announced[i] = true   # liegt hinter dem Auto: nicht nachholen
			continue
		var trigger := call_dist
		if nt.kind == "finish":
			trigger = 200.0
			if _pending_before(i):
				continue   # "Ziel 200" erst nach der letzten Kurvenansage
		if _hold_first or dist <= trigger:
			_hold_first = false
			_announce(i, dist)
			continue
		if dist > maxf(max_call_dist, 200.0) + 10.0:
			break   # Noten sind sortiert: alles Weitere ist noch nicht dran
	if d >= float(_track.get("finish_dist")) and not _finish_called:
		_finish()
	_update_voice(delta)


func _pending_before(idx: int) -> bool:
	for k in idx:
		if not notes[k].chained and not _announced.has(k):
			return true
	return false


func _timer_state() -> int:
	if _timer == null:
		return 1
	return int(_timer.get("state"))


func _connect() -> void:
	if _track == null or not is_instance_valid(_track):
		_track = get_tree().get_first_node_in_group("track")
		notes.clear()
	if _car == null or not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_last_d = -1.0
	if _timer == null or not is_instance_valid(_timer):
		_timer = get_tree().get_first_node_in_group("stage_timer")
		if _timer != null:
			if _timer.has_signal("run_reset"):
				_timer.connect("run_reset", _on_run_reset)
			if _timer.has_signal("run_finished"):
				_timer.connect("run_finished", func(_a, _b, _c, _e): _finish())


func _reset_state() -> void:
	_announced.clear()
	_queue.clear()
	_finish_called = false
	_hold_first = _timer != null and _timer_state() == 0
	if _player:
		_player.stop()


func _on_run_reset() -> void:
	_reset_state()
	_hold_first = true
	_last_d = -1.0


func _on_teleport(d: float) -> void:
	# Alles hinter dem Auto gilt als erledigt, alles davor wird neu angesagt.
	_announced.clear()
	for i in notes.size():
		if float(notes[i].entry) < d - 2.0:
			_announced[i] = true
	_queue.clear()


func _announce(i: int, dist: float) -> void:
	_announced[i] = true
	var nt := notes[i]
	var text: String = nt.call
	call_log.append({"index": i, "text": text, "car_d": _car_d, "entry": float(nt.entry), "speed": _speed,
		"time": Time.get_ticks_msec() / 1000.0})
	if log_calls:
		print("[Beifahrer] %6.0f m (%3.0f m vor Eingang, %3.0f km/h): %s" % [_car_d, dist, _speed * 3.6, text])
	note_called.emit(i, text, dist, _speed)
	if _voice_on():
		_queue.append({"index": i, "text": text, "entry": float(nt.entry)})
	else:
		_flash(i, text)


func _finish() -> void:
	if _finish_called:
		return
	_finish_called = true
	call_log.append({"index": -1, "text": "Ziel!", "car_d": _car_d, "entry": _car_d, "speed": _speed,
		"time": Time.get_ticks_msec() / 1000.0})
	if log_calls:
		print("[Beifahrer] Ziel!")
	if _voice_on():
		_queue.clear()
		_queue.append({"index": -1, "text": "Ziel!", "entry": INF})


func _print_notes() -> void:
	print("Beifahrer: %d Noten erzeugt" % notes.size())
	for nt in notes:
		print("  %6.0f m  %s%s" % [float(nt.entry), String(nt.call), "   (verkettet)" if nt.chained else ""])


# ---------------------------------------------------------------------
# Funk-Brabbeln
# ---------------------------------------------------------------------

func _voice_on() -> bool:
	return mode == "both" or mode == "babble"


func _setup_audio() -> void:
	# Eigener Bus zur Laufzeit (ohne default_bus_layout zu ändern)
	if AudioServer.get_bus_index(BUS_NAME) < 0:
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, BUS_NAME)
		AudioServer.set_bus_send(bi, "Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_NAME), babble_volume_db)
	_player = AudioStreamPlayer.new()
	_player.bus = BUS_NAME
	add_child(_player)


func _flash(index: int, text: String) -> void:
	if _display and _display.has_method("flash"):
		_display.call("flash", index)
	babble_started.emit(index, text)


func _update_voice(_delta: float) -> void:
	if not _voice_on() or _queue.is_empty():
		return
	if _player.playing:
		return
	var item: Dictionary = _queue.pop_front()
	# veraltet? (Auto schon an der Kurve) -> verwerfen
	if _car_d > float(item.entry) - 5.0:
		return
	_player.stream = babble_for(int(item.index))
	_player.play()
	_flash(int(item.index), String(item.text))
