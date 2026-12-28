class_name Codriver
extends Node
## Beifahrer (GDD 4.5): erzeugt beim Start die Noten aus der Strecke, sagt sie
## zeitrichtig an (Text-to-Speech + Funk-Klick) und zeigt die nächsten zwei als
## Pixel-Symbole (CanvasLayer "NotesLayer" mit NotesDisplay).
##
## Eigenständige Szene: Strecke, Auto und Zeitmessung werden über die Gruppen
## track, player_car und stage_timer gefunden (auch wenn sie später kommen).
## Position immer über track.project_distance(), damit Zurücksetzen und
## Neustart (stage_timer.run_reset) korrekt funktionieren.
##
## TTS braucht in project.godot: audio/general/text_to_speech = true.
## Ohne diese Einstellung, ohne Stimme oder headless wird nur protokolliert.

signal note_called(index: int, text: String, dist_to_entry: float, speed_ms: float)
signal mode_changed(new_mode: String)

const MODES := ["both", "voice", "symbols", "off"]
const MODE_NAMES := {"both": "Stimme + Symbole", "voice": "nur Stimme", "symbols": "nur Symbole", "off": "aus"}

## "voice" | "symbols" | "both" | "off" – F4 schaltet zyklisch um.
@export var mode := "both"
## Ansage so viele Sekunden vor dem Kurveneingang (bei aktuellem Tempo) ...
@export var lead_time := 3.0
## ... aber mindestens/höchstens so viele Meter vorher.
@export var min_call_dist := 40.0
@export var max_call_dist := 200.0
## Sprechgeschwindigkeit (1.0 = normal).
@export var tts_rate := 1.25
@export var tts_volume := 80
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
var _speak_delay := -1.0
var _speak_item: Dictionary = {}
var _tts_ok := false
var _voice := ""
var _click: AudioStreamPlayer
var _display: Control
var _car_d := 0.0


func _ready() -> void:
	add_to_group("codriver")
	_display = get_node_or_null("NotesLayer/NotesDisplay") as Control
	_setup_voice()
	_setup_click()


# ---------------------------------------------------------------------
# Öffentliche API
# ---------------------------------------------------------------------

func set_mode(m: String) -> void:
	if not MODES.has(m):
		return
	mode = m
	if not _voice_on():
		_queue.clear()
		if _tts_ok:
			DisplayServer.tts_stop()
	if _display and _display.has_method("show_mode"):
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


func has_voice() -> bool:
	return _tts_ok


func voice_name() -> String:
	return _voice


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
	_speak_delay = -1.0
	_finish_called = false
	_hold_first = _timer != null and _timer_state() == 0
	if _tts_ok:
		DisplayServer.tts_stop()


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
		_queue.append({"text": text, "entry": float(nt.entry)})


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
		_queue.append({"text": "Ziel!", "entry": INF})


func _print_notes() -> void:
	print("Beifahrer: %d Noten erzeugt" % notes.size())
	for nt in notes:
		print("  %6.0f m  %s%s" % [float(nt.entry), String(nt.call), "   (verkettet)" if nt.chained else ""])


# ---------------------------------------------------------------------
# Stimme (TTS) und Funk-Klick
# ---------------------------------------------------------------------

func _voice_on() -> bool:
	return mode == "both" or mode == "voice"


func _setup_voice() -> void:
	_tts_ok = false
	if DisplayServer.get_name() == "headless":
		return
	if not bool(ProjectSettings.get_setting("audio/general/text_to_speech", false)):
		push_warning("Beifahrer: TTS ist in den Projekteinstellungen aus (audio/general/text_to_speech) – nur Symbole.")
		return
	var de := DisplayServer.tts_get_voices_for_language("de")
	if de.size() > 0:
		_voice = de[0]
	else:
		var all := DisplayServer.tts_get_voices()
		if all.size() > 0:
			_voice = String(all[0].get("id", ""))
	_tts_ok = _voice != ""
	if log_calls:
		print("Beifahrer: Stimme ", _voice if _tts_ok else "keine gefunden – ohne Ton")


func _setup_click() -> void:
	_click = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.25
	_click.stream = gen
	_click.volume_db = -16.0
	add_child(_click)


## Kurzes Funk-Rauschen mit Klick (ca. 90 ms), direkt in den Generator geschrieben.
func _play_click() -> void:
	if _click == null:
		return
	_click.play()
	var pb := _click.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var rate := 22050.0
	var frames := int(rate * 0.09)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp := 0.0
	for f in mini(frames, pb.get_frames_available()):
		var t := f / rate
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.55)            # leicht gefiltertes Rauschen
		var env := exp(-t * 30.0) * 0.35
		var s := (noise - lp) * env
		if f < 3:
			s += 0.8 * (1.0 if f % 2 == 0 else -1.0)   # Klick
		pb.push_frame(Vector2(s, s))


func _update_voice(delta: float) -> void:
	if not _voice_on():
		return
	if _speak_delay >= 0.0:
		_speak_delay -= delta
		if _speak_delay < 0.0:
			var text: String = _speak_item.get("text", "")
			if _tts_ok and text != "":
				DisplayServer.tts_speak(text, _voice, tts_volume, 1.0, tts_rate)
		return
	if _queue.is_empty():
		return
	if _tts_ok and DisplayServer.tts_is_speaking():
		return
	var item: Dictionary = _queue.pop_front()
	# veraltet? (Auto schon an der Kurve) -> verwerfen
	if _car_d > float(item.entry) - 5.0:
		return
	_speak_item = item
	_play_click()
	_speak_delay = 0.1
