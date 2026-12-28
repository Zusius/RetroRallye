extends Node
## Wurzel des Spiels: Spielablauf fuer den Vertical Slice.
##
## - Haengt Controller-Rueckmeldung (haptics.gd) sowie, falls vorhanden,
##   Beifahrer und Ghost-System zur Laufzeit an.
## - Merkt sich laufend die letzte gueltige Stelle auf der Strecke.
## - reset_car kurz  -> zurueck auf die Strecke (+5 s Strafe im Lauf, Schaden bleibt);
##   vor dem Start ohne Strafe auf den Spawn.
## - reset_car 1 s halten oder restart_stage -> Neustart der Etappe.
## Einziger Knoten, der reset_car/restart_stage auswertet (siehe CONTRACTS.md).

const CODRIVER_SCENE := "res://scenes/codriver/codriver.tscn"
const GHOST_SCENE := "res://scenes/ghost/ghost_system.tscn"
const CAR_AUDIO_SCENE := "res://scenes/audio/car_audio.tscn"

## Strafe fuer Zuruecksetzen auf die Strecke (s).
@export var reset_penalty_sec: float = 5.0
## So lange reset_car halten fuer Neustart (s).
@export var restart_hold_time: float = 1.0
## Abstand der Streckenproben (s).
@export var sample_interval: float = 0.25
## Mindesttempo entlang der Strecke fuer eine gueltige Probe (m/s).
@export var min_forward_speed: float = 1.0
## Hoehe ueber der Fahrbahnmitte beim Zuruecksetzen (m).
@export var reset_height: float = 0.5
## So viele Meter vor der letzten gueltigen Stelle wird zurueckgesetzt,
## damit man nicht direkt wieder am Abflugpunkt steht.
@export var reset_back_distance: float = 8.0

## 0..1 waehrend reset_car gehalten wird (fuer die HUD-Anzeige "NEUSTART...").
var restart_hold_progress: float = 0.0
## Letzte gueltige Lauflaenge auf der Strecke (m), -1 = keine.
var last_valid_dist: float = -1.0

var _hold_time := 0.0
var _hold_active := false
var _hold_consumed := false
var _sample_accum := 0.0


func _ready() -> void:
	add_to_group("game_main")
	var haptics: Node = preload("res://scripts/core/haptics.gd").new()
	haptics.name = "Haptics"
	add_child(haptics)
	_add_optional_scene(CODRIVER_SCENE, "CoDriver")
	_add_optional_scene(GHOST_SCENE, "GhostSystem")
	_add_optional_scene(CAR_AUDIO_SCENE, "CarAudio")
	restart_stage()


func _add_optional_scene(path: String, node_name: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("Main: %s konnte nicht geladen werden." % path)
		return
	var n := ps.instantiate()
	n.name = node_name
	add_child(n)


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("restart_stage"):
		_cancel_hold()
		restart_stage()

	# reset_car: Kurz-Druck erst beim Loslassen, Halten = Neustart.
	var pressed := Input.is_action_pressed("reset_car")
	if pressed:
		if not _hold_active:
			_hold_active = true
			_hold_consumed = false
			_hold_time = 0.0
		elif not _hold_consumed:
			_hold_time += delta
		if not _hold_consumed and _hold_time >= restart_hold_time:
			_hold_consumed = true
			restart_stage()
	elif _hold_active:
		if not _hold_consumed:
			reset_to_track()
		_cancel_hold()
	restart_hold_progress = 0.0 if (_hold_consumed or not _hold_active) \
			else clampf(_hold_time / restart_hold_time, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	_sample_accum += delta
	if _sample_accum >= sample_interval:
		_sample_accum = 0.0
		_sample_track_position()


func _cancel_hold() -> void:
	_hold_active = false
	_hold_consumed = false
	_hold_time = 0.0
	restart_hold_progress = 0.0


# --- oeffentliche API -------------------------------------------------------

## Neustart der Etappe: Spawn, Zeit auf Bereit, Schaden repariert, Kulisse ueber run_reset.
func restart_stage() -> void:
	var car := _car()
	var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
	if car == null or spawn == null:
		push_warning("Main: Auto oder SpawnPoint nicht gefunden.")
		return
	car.reset_to(spawn.global_transform)
	if car.has_method("repair_all"):
		car.repair_all()
	get_tree().call_group("stage_timer", "reset_run")
	get_tree().call_group("chase_camera", "snap")
	last_valid_dist = _dist_of(spawn.global_position)
	_sample_accum = 0.0


## Kurzes Zuruecksetzen: im Lauf auf die letzte gueltige Stelle (+Strafe),
## vor dem Start ohne Strafe auf den Spawn. Schaden bleibt.
func reset_to_track() -> void:
	var car := _car()
	if car == null:
		return
	var timer := get_tree().get_first_node_in_group("stage_timer")
	var timer_state := int(timer.get("state")) if timer and "state" in timer else -1
	if timer_state == StageTimer.State.READY:
		var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
		if spawn:
			car.reset_to(spawn.global_transform)
			get_tree().call_group("chase_camera", "snap")
		return
	var xf: Variant = _track_reset_transform()
	if xf == null:
		var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
		if spawn == null:
			return
		xf = spawn.global_transform
	car.reset_to(xf)
	get_tree().call_group("chase_camera", "snap")
	if timer_state == StageTimer.State.RUNNING and timer.has_method("add_penalty"):
		timer.add_penalty(reset_penalty_sec)
	_sample_accum = 0.0


# --- intern -----------------------------------------------------------------

func _car() -> RigidBody3D:
	return get_tree().get_first_node_in_group("player_car") as RigidBody3D


func _track() -> Node3D:
	var t := get_tree().get_first_node_in_group("track") as Node3D
	if t and t.has_method("transform_at") and t.has_method("project_distance"):
		return t
	return null


func _dist_of(world_pos: Vector3) -> float:
	var t := _track()
	return float(t.project_distance(world_pos)) if t else -1.0


func _track_reset_transform() -> Variant:
	var t := _track()
	if t == null or last_valid_dist < 0.0:
		return null
	var d := maxf(last_valid_dist - reset_back_distance, 0.0)
	var xf: Transform3D = t.global_transform * t.transform_at(d)
	xf.basis = xf.basis.orthonormalized()
	xf.origin += Vector3.UP * reset_height
	return xf


## Merkt sich die Lauflaenge, wenn das Auto auf der Fahrbahn ist, Bodenkontakt
## hat und entlang der Strecke vorwaerts faehrt.
func _sample_track_position() -> void:
	var car := _car()
	var t := _track()
	if car == null or t == null:
		return
	if "is_grounded" in car and not bool(car.get("is_grounded")):
		return
	var pos := car.global_position
	var d := float(t.project_distance(pos))
	var center: Transform3D = t.global_transform * t.transform_at(d)
	var fwd := -center.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rel := pos - center.origin
	rel.y = 0.0
	var lateral := rel.length()
	var half_w := float(t.half_width_at(d)) if t.has_method("half_width_at") else 4.0
	if lateral >= half_w:
		return
	if car.linear_velocity.dot(fwd) < min_forward_speed:
		return
	last_valid_dist = d
