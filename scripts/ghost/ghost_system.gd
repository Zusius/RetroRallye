extends Node
## Ghost-Auto und lokale Bestenliste (GDD 5.1, 9.1).
##
## Wird von main.gd zur Laufzeit als res://scenes/ghost/ghost_system.tscn unter Main
## gehaengt. Findet alles ueber Gruppen (player_car, stage_timer, track) und bindet
## sich nach, wenn Knoten spaeter kommen.
##
## - Aufzeichnung: ab run_started jeden SAMPLE_TICKS-ten Lauf-Tick (30 Hz) die
##   Welt-Transform des Autos + Lenkwinkel/Raddrehung. run_reset verwirft.
## - Wiedergabe: Bestzeit-Fahrt der Etappe synchron zu StageTimer.ticks, interpoliert.
## - run_finished: Eintrag in die Bestenliste (user://leaderboard.json), Ghost-Datei
##   fuer die Top 3, Panel einblenden.
## - Taste G: Ghost an/aus, Tab: Bestenliste ein/aus.
##
## Ghost-Datei (user://ghosts/<stage>_<id>.json):
## { "format": 1, "game_version": "0.2-proto", "stage_id": "test_track", "entry_id": "...",
##   "car": "car", "physics_rate": 120, "sample_rate": 30, "sample_ticks": 4,
##   "ticks": 15400, "time_ms": 128345,
##   "fields": ["px","py","pz","qx","qy","qz","qw","steer","spin_f","spin_r"],
##   "samples": [[px,py,pz,qx,qy,qz,qw,steer,spin_f,spin_r], ...] }
## Sample k gehoert zum Lauf-Tick k * sample_ticks.

const GhostCar := preload("res://scripts/ghost/ghost_car.gd")
const LBPanel := preload("res://scripts/ghost/leaderboard_panel.gd")
const Online := preload("res://scripts/save/online.gd")
const Rally := preload("res://scripts/core/rally.gd")   # In der Rallye: kein Ghost, kein Eintrag bei der Zeitjagd

const FIELDS := ["px", "py", "pz", "qx", "qy", "qz", "qw", "steer", "spin_f", "spin_r"]
const STRIDE := 10
const SAMPLE_TICKS := 4
const DEFAULT_CAR_SCENE := "res://scenes/car/car.tscn"

## Spielername fuer neue Eintraege (spaeter Eingabe).
@export var player_name: String = "Spieler"
## Datei der Bestenliste; Ghosts liegen daneben unter ghosts/.
@export var leaderboard_path: String = "user://leaderboard.json"
## Ghost beim Start sichtbar.
@export var ghost_enabled: bool = true
## Fester Stage-Name; leer = aus der Strecke ableiten.
@export var stage_id_override: String = ""
## Dauer des Ausblendens am Ende (s).
@export var end_fade_time: float = 1.5

var leaderboard: Leaderboard
var stage_id: String = ""
## Platz des letzten Ziellaufs (0 = nicht in Top 10), id des Eintrags.
var last_place: int = 0
var last_entry_id: String = ""

var _timer: Node
var _car: Node3D
var _track: Node
var _world: Node3D
var _ghost: GhostCar
var _panel: LBPanel
var _layer: CanvasLayer

var _recording := false
var _rec := PackedFloat32Array()
var _rec_wheels: Array[Node3D] = []   # Steer FL, Spin FL, Spin RL des Autos

var _play := PackedFloat32Array()     # aktuell wiedergegebener Ghost
var _play_ticks: int = 0              # Laenge des Ghost-Laufs in Ticks
var _play_tick: float = 0.0
var _play_penalty: float = 0.0        # Strafzeit des Ghost-Laufs in Ticks
var _split := PackedFloat32Array()    # Ghost-Zeit (Ticks inkl. Strafe) je Streckenmeter
var _play_active := false
var _end_fade := 1.0
var _pending_play: Dictionary = {}    # neuer Bestzeit-Ghost, wird beim naechsten Reset/Start uebernommen


func _ready() -> void:
	add_to_group("ghost_system")
	leaderboard = Leaderboard.new(leaderboard_path)
	leaderboard.load_file()
	_layer = get_node_or_null("LeaderboardLayer") as CanvasLayer
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.name = "LeaderboardLayer"
		_layer.layer = 5
		add_child(_layer)
	_panel = LBPanel.new()
	_panel.name = "LeaderboardPanel"
	_layer.add_child(_panel)
	_panel.visible = false
	Online.of(get_tree()).submitted.connect(func(stage: String, place: int, _total: int) -> void:
		if stage == stage_id:
			_panel.online_place = place)
	_bind()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_G:
		set_ghost_enabled(not ghost_enabled)
		get_viewport().set_input_as_handled()
	elif k.physical_keycode == KEY_TAB:
		toggle_panel()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_bind()
	if _timer == null:
		return
	var st := int(_timer.get("state"))
	var t := int(_timer.get("ticks"))
	if _recording and st == StageTimer.State.RUNNING and is_instance_valid(_car):
		while (_rec.size() / STRIDE) * SAMPLE_TICKS <= t:
			_append_sample()
	_update_ghost(st, t, delta)


func _process(_delta: float) -> void:
	if _ghost and is_instance_valid(_ghost):
		var cam := _ghost.get_viewport().get_camera_3d() if _ghost.is_inside_tree() else null
		_ghost.update_fade(cam)


# --- oeffentliche API -------------------------------------------------------

func set_ghost_enabled(on: bool) -> void:
	ghost_enabled = on
	_apply_alpha()


func toggle_panel() -> void:
	if Rally.driving:
		return
	if _panel.visible:
		_panel.visible = false
	else:
		show_panel(last_entry_id)


func show_panel(highlight_id: String = "", current_ms: int = -1) -> void:
	_panel.show_list(stage_id, leaderboard.get_entries(stage_id), highlight_id,
			last_place == 1 and highlight_id != "" and highlight_id == last_entry_id, current_ms)


func get_ghost_node() -> Node3D:
	return _ghost


func has_ghost() -> bool:
	return not Rally.driving and _play.size() >= STRIDE


## Ghost-Weltposition einer Lauf-Zeit (Ticks) - fuer Tests/HUD.
func ghost_transform_at(tick: float) -> Transform3D:
	return _sample_xf(_play, tick / SAMPLE_TICKS)


## Beste gespeicherte Zeit dieser Etappe in Ticks (inkl. Strafe), -1 = keine.
func best_ticks() -> int:
	if Rally.driving:
		var ms := Rally.best_leg_ms(Rally.leg)
		return -1 if ms < 0 else roundi(ms * Engine.physics_ticks_per_second / 1000.0)
	var e: Array = leaderboard.get_entries(stage_id)
	if e.is_empty():
		return -1
	return roundi(float(e[0].get("time_ms", 0)) * Engine.physics_ticks_per_second / 1000.0)


## Zeit in Ticks (inkl. Strafe), zu der der Ghost bei Lauflaenge dist war; -1 = unbekannt.
func ghost_ticks_at(dist: float) -> float:
	if not has_ghost() or not is_instance_valid(_track):
		return -1.0
	if _split.is_empty():
		_build_split()
	var i := int(dist)
	if i < 0 or i + 1 >= _split.size():
		return -1.0
	return lerpf(_split[i], _split[i + 1], dist - i)


func _build_split() -> void:
	var n := _play.size() / STRIDE
	# Zuruecksetzer des Ghosts erkennen (Sprung), Strafe dort anrechnen
	var jumps: Array[int] = []
	var prev := Vector3(_play[0], _play[1], _play[2])
	for i in range(1, n):
		var q := Vector3(_play[i * STRIDE], _play[i * STRIDE + 1], _play[i * STRIDE + 2])
		if q.distance_to(prev) > 4.0:
			jumps.append(i)
		prev = q
	var last_t := 0.0
	var last_d := 0.0
	_split.append(0.0)
	for i in range(0, n, 4):
		var o := i * STRIDE
		var d := float(_track.call("project_distance", Vector3(_play[o], _play[o + 1], _play[o + 2])))
		var t := float(i * SAMPLE_TICKS)
		if not jumps.is_empty():
			t += _play_penalty * jumps.filter(func(j: int) -> bool: return j <= i).size() / jumps.size()
		if d <= last_d:
			continue
		while _split.size() <= int(d):
			_split.append(lerpf(last_t, t, clampf((_split.size() - last_d) / (d - last_d), 0.0, 1.0)))
		last_d = d
		last_t = t


# --- Anbindung --------------------------------------------------------------

func _bind() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_timer):
		_timer = get_tree().get_first_node_in_group("stage_timer")
		if _timer:
			_timer.connect("run_started", _on_run_started)
			_timer.connect("run_finished", _on_run_finished)
			_timer.connect("run_reset", _on_run_reset)
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_rec_wheels.clear()
		if _car:
			var wheels := _car.find_child("Wheels", true, false)
			if wheels:
				for p in ["FL/Steer", "FL/Steer/Spin", "RL/Steer/Spin"]:
					_rec_wheels.append(wheels.get_node_or_null(p) as Node3D)
	if not is_instance_valid(_track):
		_track = get_tree().get_first_node_in_group("track")
		if _track or stage_id == "":
			var sid := _compute_stage_id()
			if sid != stage_id:
				stage_id = sid
				_load_best_ghost()
	if not is_instance_valid(_ghost) and is_instance_valid(_car):
		_build_ghost()


func _compute_stage_id() -> String:
	if stage_id_override != "":
		return Leaderboard._safe(stage_id_override)
	if _track and "run_id" in _track and str(_track.run_id) != "":
		return Leaderboard._safe(str(_track.run_id))
	if _track:
		var p: String = _track.scene_file_path
		var base := p.get_file().get_basename() if p != "" else String(_track.name).to_snake_case()
		return Leaderboard._safe(base)
	return "unknown_stage"


func _find_world() -> Node3D:
	var w := get_tree().get_first_node_in_group("world") as Node3D
	if w:
		return w
	var main := get_parent()
	if main:
		w = main.get_node_or_null("GameView/SubViewport/World") as Node3D
		if w:
			return w
	if is_instance_valid(_car) and _car.get_parent() is Node3D:
		return _car.get_parent()
	return null


func _build_ghost() -> void:
	_world = _find_world()
	if _world == null:
		return
	var path: String = _car.scene_file_path if _car.scene_file_path != "" else DEFAULT_CAR_SCENE
	var ps := load(path) as PackedScene
	if ps == null and path != DEFAULT_CAR_SCENE:
		ps = load(DEFAULT_CAR_SCENE) as PackedScene
	var g := GhostCar.new()
	g.name = "GhostCar"
	if not g.build_from_scene(ps):
		push_warning("GhostSystem: keine Auto-Optik gefunden, Ghost deaktiviert.")
		g.free()
		return
	_world.add_child(g)
	_ghost = g
	_place_ghost_at_start()


# --- Aufzeichnung -----------------------------------------------------------

func _append_sample() -> void:
	var xf := _car.global_transform
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	var steer := 0.0
	var spin_f := 0.0
	var spin_r := 0.0
	if _rec_wheels.size() == 3:
		if is_instance_valid(_rec_wheels[0]): steer = _rec_wheels[0].rotation.y
		if is_instance_valid(_rec_wheels[1]): spin_f = _rec_wheels[1].rotation.x
		if is_instance_valid(_rec_wheels[2]): spin_r = _rec_wheels[2].rotation.x
	_rec.append_array(PackedFloat32Array([xf.origin.x, xf.origin.y, xf.origin.z,
			q.x, q.y, q.z, q.w, steer, spin_f, spin_r]))


func _on_run_started() -> void:
	_adopt_pending()
	_rec = PackedFloat32Array()
	_recording = is_instance_valid(_car)
	if _recording:
		_append_sample()   # Sample 0 = Tick 0
	_play_tick = 0.0
	_play_active = has_ghost()
	_end_fade = 1.0
	_panel.visible = false
	_apply_alpha()


func _on_run_finished(time_sec: float, _best: float, _delta: float, _had_prev: bool) -> void:
	if not _recording:
		return
	_recording = false
	if Rally.driving:
		return
	var run_ticks := int(_timer.get("ticks"))
	if is_instance_valid(_car):
		while (_rec.size() / STRIDE) * SAMPLE_TICKS <= run_ticks:
			_append_sample()   # bis einschliesslich Ziel-Tick auffuellen
	var penalty_ticks := int(_timer.get("penalty_ticks")) if "penalty_ticks" in _timer else 0
	var rate := Engine.physics_ticks_per_second
	var time_ms := roundi(time_sec * 1000.0)
	var used: Vector2 = _car.assists_used if is_instance_valid(_car) and "assists_used" in _car else Vector2.ZERO
	var steering := used.x
	var traction := used.y
	var entry := {
		"id": Leaderboard.make_id(),
		"name": player_name,
		"time_ms": time_ms,
		"penalty_ms": roundi(penalty_ticks * 1000.0 / rate),
		"date": Leaderboard.now_iso(),
		"assists": {"steering": snappedf(steering, 0.001), "traction": snappedf(traction, 0.001)},
		"assisted": steering > 0.0 or traction > 0.0,
	}
	var ghost := _make_ghost_dict(_rec, run_ticks, time_ms)
	last_entry_id = str(entry["id"])
	last_place = leaderboard.add_entry(stage_id, entry, ghost)
	if last_place == 1:
		_pending_play = ghost
	Online.of(get_tree()).submit(stage_id, entry, ghost)
	show_panel(last_entry_id if last_place > 0 else "", -1 if last_place > 0 else time_ms)


func _on_run_reset() -> void:
	_recording = false
	_rec = PackedFloat32Array()
	_adopt_pending()
	_play_active = false
	_end_fade = 1.0
	_panel.visible = false
	_place_ghost_at_start()


func _make_ghost_dict(samples: PackedFloat32Array, run_ticks: int, time_ms: int) -> Dictionary:
	var arr: Array = []
	var n := samples.size() / STRIDE
	arr.resize(n)
	for i in n:
		var o := i * STRIDE
		arr[i] = [snappedf(samples[o], 0.001), snappedf(samples[o + 1], 0.001), snappedf(samples[o + 2], 0.001),
				snappedf(samples[o + 3], 0.0001), snappedf(samples[o + 4], 0.0001),
				snappedf(samples[o + 5], 0.0001), snappedf(samples[o + 6], 0.0001),
				snappedf(samples[o + 7], 0.001), snappedf(samples[o + 8], 0.01), snappedf(samples[o + 9], 0.01)]
	var car_name := "car"
	if is_instance_valid(_car) and _car.scene_file_path != "":
		car_name = _car.scene_file_path.get_file().get_basename()
	return {
		"format": Leaderboard.FORMAT,
		"game_version": Leaderboard.GAME_VERSION,
		"stage_id": stage_id,
		"car": car_name,
		"physics_rate": Engine.physics_ticks_per_second,
		"sample_rate": Engine.physics_ticks_per_second / SAMPLE_TICKS,
		"sample_ticks": SAMPLE_TICKS,
		"ticks": run_ticks,
		"time_ms": time_ms,
		"fields": FIELDS,
		"samples": arr,
	}


# --- Wiedergabe -------------------------------------------------------------

func _load_best_ghost() -> void:
	_set_play(leaderboard.best_ghost(stage_id))


func _adopt_pending() -> void:
	if not _pending_play.is_empty():
		_set_play(_pending_play)
		_pending_play = {}


func _set_play(g: Dictionary) -> void:
	_play = PackedFloat32Array()
	_play_ticks = 0
	_play_penalty = 0.0
	_split = PackedFloat32Array()
	if g.is_empty():
		return
	var st := int(g.get("sample_ticks", SAMPLE_TICKS))
	var samples: Array = g.get("samples", [])
	for s in samples:
		if typeof(s) != TYPE_ARRAY or (s as Array).size() < 7:
			_play = PackedFloat32Array()
			return
		var row := PackedFloat32Array()
		row.resize(STRIDE)
		for i in mini((s as Array).size(), STRIDE):
			row[i] = float(s[i])
		_play.append_array(row)
	if st != SAMPLE_TICKS:
		_play = _resample(_play, st)
	_play_ticks = int(g.get("ticks", (_play.size() / STRIDE - 1) * SAMPLE_TICKS))
	_play_penalty = maxf(0.0, float(g.get("time_ms", 0)) * Engine.physics_ticks_per_second / 1000.0 - _play_ticks)
	if _play_penalty < 2.0:
		_play_penalty = 0.0   # nur Rundung


## Fremde Abtastraten auf SAMPLE_TICKS umrechnen (fuer spaetere Formate).
func _resample(src: PackedFloat32Array, src_ticks: int) -> PackedFloat32Array:
	var n := src.size() / STRIDE
	var total := (n - 1) * src_ticks
	var out := PackedFloat32Array()
	var k := 0
	while k * SAMPLE_TICKS <= total:
		var f := float(k * SAMPLE_TICKS) / src_ticks
		var i := mini(int(f), n - 1)
		var j := mini(i + 1, n - 1)
		var a := f - i
		for c in STRIDE:
			out.append(lerpf(src[i * STRIDE + c], src[j * STRIDE + c], a))
		k += 1
	return out


func _update_ghost(st: int, t: int, delta: float) -> void:
	if not is_instance_valid(_ghost) or not has_ghost():
		return
	var last_tick := float((_play.size() / STRIDE - 1) * SAMPLE_TICKS)
	if st == StageTimer.State.RUNNING and _play_active:
		_play_tick = float(t)
	elif st == StageTimer.State.FINISHED and _play_active:
		_play_tick += 1.0   # Spieler im Ziel: Ghost faehrt seinen Lauf zu Ende
	else:
		return
	if _play_tick >= last_tick:
		_play_tick = last_tick
		_end_fade = maxf(0.0, _end_fade - delta / maxf(end_fade_time, 0.01))
		_apply_alpha()
	_pose_at(_play_tick)


func _place_ghost_at_start() -> void:
	if not is_instance_valid(_ghost):
		return
	_end_fade = 1.0
	_apply_alpha()
	if has_ghost():
		_pose_at(0.0)
		_ghost.reset_physics_interpolation()


func _pose_at(tick: float) -> void:
	var f := tick / SAMPLE_TICKS
	var n := _play.size() / STRIDE
	var i := clampi(int(floor(f)), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var a := clampf(f - i, 0.0, 1.0)
	var oi := i * STRIDE
	var oj := j * STRIDE
	_ghost.apply_pose(_sample_xf(_play, f),
			lerp_angle(_play[oi + 7], _play[oj + 7], a),
			lerp_angle(_play[oi + 8], _play[oj + 8], a),
			lerp_angle(_play[oi + 9], _play[oj + 9], a))


func _sample_xf(data: PackedFloat32Array, f: float) -> Transform3D:
	var n := data.size() / STRIDE
	if n == 0:
		return Transform3D.IDENTITY
	var i := clampi(int(floor(f)), 0, n - 1)
	var j := mini(i + 1, n - 1)
	var a := clampf(f - i, 0.0, 1.0)
	var oi := i * STRIDE
	var oj := j * STRIDE
	var pa := Vector3(data[oi], data[oi + 1], data[oi + 2])
	var pb := Vector3(data[oj], data[oj + 1], data[oj + 2])
	var qa := Quaternion(data[oi + 3], data[oi + 4], data[oi + 5], data[oi + 6]).normalized()
	var qb := Quaternion(data[oj + 3], data[oj + 4], data[oj + 5], data[oj + 6]).normalized()
	# Teleport (Zuruecksetzen) nicht interpolieren.
	if pa.distance_to(pb) > 8.0:
		a = 0.0
	return Transform3D(Basis(qa.slerp(qb, a)), pa.lerp(pb, a))


func _apply_alpha() -> void:
	if is_instance_valid(_ghost):
		_ghost.set_alpha_scale((1.0 if ghost_enabled and not Rally.driving else 0.0) * _end_fade)
		_ghost.update_fade(_ghost.get_viewport().get_camera_3d() if _ghost.is_inside_tree() else null)
