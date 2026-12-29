extends Node
## Belohnung fürs Driften: Punkte nach Tempo und Winkel, dazu ein kurzer Turbo-Schub am
## Ende eines sauberen Drifts. Punkte ändern die Zeit nicht, der Schub hilft jedem gleich.
## Treffer, Zurücksetzen oder Abflug: der laufende Drift zählt nicht.

const SettingsPath := "user://drift.cfg"
const MIN_KMH := 35.0
const MAX_ANGLE := 75.0
const END_TIME := 0.35               ## so lange darf der Drift für den nächsten Schwung abreißen
const MIN_POINTS := 100
const KICK_PER_POINT := 0.004        ## Sekunden Schub je Punkt ...
const KICK_MAX := 1.8                ## ... höchstens
const SHOW_TIME := 1.5
const RANKS := [[1000, "IRRE!"], [500, "STARK!"], [MIN_POINTS, "SAUBER!"]]

var running := 0.0                   ## Punkte des laufenden Drifts
var total := 0                       ## Punkte in diesem Lauf
var best := 0                        ## bester Lauf auf dieser Etappe
var is_record := false
var message := ""
var message_good := true
var message_t := 0.0
var _gap := 0.0
var _car: RigidBody3D
var _track: Node3D
var _timer: StageTimer


func _ready() -> void:
	add_to_group("drift_score")
	_bind.call_deferred()


func _bind() -> void:
	_car = get_tree().get_first_node_in_group("player_car") as RigidBody3D
	_track = get_tree().get_first_node_in_group("track") as Node3D
	_timer = get_tree().get_first_node_in_group("stage_timer") as StageTimer
	if _car:
		_car.collided.connect(_on_collided)
	if _timer:
		_timer.run_reset.connect(_clear)
		_timer.run_started.connect(_clear)
		_timer.penalty_added.connect(_lose.unbind(2))
		_timer.run_finished.connect(_on_finished.unbind(4))
	_clear()


func _clear() -> void:
	running = 0.0
	total = 0
	message_t = 0.0
	is_record = false
	var cf := ConfigFile.new()
	cf.load(SettingsPath)
	best = int(cf.get_value("best", _track.run_id, 0)) if _track else 0


func _physics_process(delta: float) -> void:
	message_t = maxf(message_t - delta, 0.0)
	if _timer == null or _car == null or _timer.state != StageTimer.State.RUNNING:
		return
	var angle := absf(_car.slip_angle_deg)
	var on: bool = _car.is_drifting and _car.speed_kmh > MIN_KMH and angle < MAX_ANGLE
	if on:
		var q: Dictionary = _track.nearest(_car.global_position.x, _car.global_position.z)
		if float(q.dist) > float(q.half_width) + 2.0:
			_lose()
			return
		if _car.is_grounded:
			running += _car.speed_kmh * sin(deg_to_rad(minf(angle, 45.0))) * 3.0 * delta
		_gap = 0.0
	elif running > 0.0:
		_gap += delta
		if _gap > END_TIME:
			_bank()


func _bank() -> void:
	var pts := roundi(running)
	running = 0.0
	if pts < MIN_POINTS:
		return
	total += pts
	for r: Array in RANKS:
		if pts >= int(r[0]):
			_say("%s +%d" % [r[1], pts], true)
			break
	_car.drift_kick = clampf(pts * KICK_PER_POINT, 0.4, KICK_MAX)


func _lose() -> void:
	if running >= MIN_POINTS:
		_say("DRIFT VERLOREN", false)
	running = 0.0


func _say(text: String, good: bool) -> void:
	message = text
	message_good = good
	message_t = SHOW_TIME


func _on_collided(body: Node, _p: Vector3, _n: Vector3, speed: float) -> void:
	if body is StaticBody3D and speed > 2.0:
		_lose()


func _on_finished() -> void:
	_bank()
	is_record = total > best
	if is_record:
		var cf := ConfigFile.new()
		cf.load(SettingsPath)
		cf.set_value("best", _track.run_id, total)
		cf.save(SettingsPath)
