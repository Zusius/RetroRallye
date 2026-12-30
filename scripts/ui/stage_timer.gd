class_name StageTimer
extends Node
## Etappen-Zeitmessung: Bereit -> laeuft (Auto betritt start_line) -> Ziel (finish_line).
##
## Zeit wird in Physik-Ticks gezaehlt (eigener Zaehler in _physics_process, also
## pausierbar) und in Sekunden umgerechnet: Genauigkeit 1 Tick (1/120 s).
## Start-/Ziel-Area3D werden ueber die Gruppen gefunden und laufend nachverbunden,
## falls die Strecke spaeter geladen oder ersetzt wird.
##
## Zuruecksetzen auf "Bereit" nur ueber reset_run() (main.gd beim Neustart):
##        get_tree().call_group("stage_timer", "reset_run")
## Der Timer wertet reset_car/restart_stage NICHT selbst aus (Contract).
## Optional (Standard aus): Respawn-Erkennung per Sprung nahe dem spawn_point.
##
## Strafen: add_penalty(s) waehrend des Laufs. ticks = reine Fahrzeit,
## total_ticks() = Fahrzeit + Strafen. Bestzeit, Delta und run_finished
## beziehen sich auf die Gesamtzeit.

signal state_changed(new_state: int)
signal run_started
## time/best in Sekunden; delta = time - vorherige Bestzeit (nur gueltig, wenn had_previous_best).
signal run_finished(time_sec: float, best_sec: float, delta_sec: float, had_previous_best: bool)
signal run_reset
signal penalty_added(seconds: float, total_penalty_sec: float)

enum State { READY, RUNNING, FINISHED }

const STATE_NAMES := ["Bereit", "Laeuft", "Ziel"]

## Respawn automatisch erkennen (Sprung + Naehe zum spawn_point). Standard aus:
## ein Zuruecksetzen auf die Strecke nahe dem Start wuerde sonst faelschlich resetten.
@export var auto_reset_on_respawn: bool = false
## Sprung pro Tick (m), ab dem ein Teleport angenommen wird.
@export var respawn_jump_distance: float = 8.0
## So nah (m) muss das Auto nach dem Sprung am spawn_point sein.
@export var respawn_radius: float = 6.0

var state: State = State.READY
## Reine Fahrzeit des laufenden bzw. letzten Laufs (Ticks).
var ticks: int = 0
## Strafzeit des laufenden bzw. letzten Laufs (Ticks).
var penalty_ticks: int = 0
## Beste GESAMTZEIT (inkl. Strafen) der Sitzung in Ticks, -1 = noch keine.
var best_ticks: int = -1
## Freie Fahrt: Es fehlen noch Wegpunkte, die Ziellinie zählt nicht (setzt checkpoints.gd).
var locked := false
## Delta des letzten Ziellaufs zur damals gueltigen Bestzeit (Ticks).
var last_delta_ticks: int = 0
var last_had_previous_best: bool = false
var last_was_new_best: bool = false

var _start_area: Area3D
var _finish_area: Area3D
var _car: Node3D
var _last_car_pos := Vector3.ZERO
var _has_last_pos := false


func _ready() -> void:
	add_to_group("stage_timer")
	_connect_areas()


func _physics_process(_delta: float) -> void:
	_connect_areas()

	if state == State.RUNNING:
		ticks += 1

	_check_respawn()


# --- oeffentliche API -------------------------------------------------------

func reset_run() -> void:
	ticks = 0
	penalty_ticks = 0
	_set_state(State.READY)
	run_reset.emit()


## Fahrzeit + Strafen.
func total_ticks() -> int:
	return ticks + penalty_ticks


## Strafe aufschlagen; wirkt nur, waehrend der Lauf laeuft.
func add_penalty(seconds: float) -> void:
	if state != State.RUNNING or seconds <= 0.0:
		return
	penalty_ticks += roundi(seconds * Engine.physics_ticks_per_second)
	penalty_added.emit(seconds, ticks_to_seconds(penalty_ticks))


func penalty_seconds() -> float:
	return ticks_to_seconds(penalty_ticks)


func get_state_name() -> String:
	return STATE_NAMES[state]


## Gesamtzeit inkl. Strafen in Sekunden.
func elapsed_seconds() -> float:
	return ticks_to_seconds(total_ticks())


func best_seconds() -> float:
	return -1.0 if best_ticks < 0 else ticks_to_seconds(best_ticks)


func has_best() -> bool:
	return best_ticks >= 0


static func ticks_to_seconds(t: int) -> float:
	return float(t) / float(Engine.physics_ticks_per_second)


## mm:ss.cc (Hundertstel abgerundet).
static func format_ticks(t: int) -> String:
	if t < 0:
		return "--:--.--"
	var cs: int = (t * 100) / Engine.physics_ticks_per_second
	return "%02d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]


## Vorzeichenbehaftetes Delta, z. B. "+01.23" oder "-00.40" (ab einer Minute mit m:).
static func format_delta_ticks(t: int) -> String:
	var sign_str := "-" if t < 0 else "+"
	var cs: int = (absi(t) * 100) / Engine.physics_ticks_per_second
	if cs >= 6000:
		return "%s%d:%02d.%02d" % [sign_str, cs / 6000, (cs / 100) % 60, cs % 100]
	return "%s%02d.%02d" % [sign_str, cs / 100, cs % 100]


# --- intern -----------------------------------------------------------------

func _set_state(s: State) -> void:
	if s == state:
		return
	state = s
	state_changed.emit(state)


func _connect_areas() -> void:
	if not is_instance_valid(_start_area):
		_start_area = _find_area("start_line")
		if _start_area and not _start_area.body_entered.is_connected(_on_start_entered):
			_start_area.body_entered.connect(_on_start_entered)
	if not is_instance_valid(_finish_area):
		_finish_area = _find_area("finish_line")
		if _finish_area and not _finish_area.body_entered.is_connected(_on_finish_entered):
			_finish_area.body_entered.connect(_on_finish_entered)


func _find_area(group: String) -> Area3D:
	if not is_inside_tree():
		return null
	for n in get_tree().get_nodes_in_group(group):
		if n is Area3D:
			return n
	return null


func _on_start_entered(body: Node) -> void:
	if not body.is_in_group("player_car"):
		return
	if state == State.READY:
		ticks = 0
		penalty_ticks = 0
		_set_state(State.RUNNING)
		run_started.emit()


func _on_finish_entered(body: Node) -> void:
	if not body.is_in_group("player_car"):
		return
	if state != State.RUNNING or locked:
		return
	var total := total_ticks()
	last_had_previous_best = best_ticks >= 0
	last_delta_ticks = total - best_ticks if last_had_previous_best else 0
	last_was_new_best = not last_had_previous_best or total < best_ticks
	if last_was_new_best:
		best_ticks = total
	_set_state(State.FINISHED)
	run_finished.emit(elapsed_seconds(), best_seconds(),
			ticks_to_seconds(last_delta_ticks), last_had_previous_best)


func _check_respawn() -> void:
	if not auto_reset_on_respawn:
		return
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_has_last_pos = false
		if _car == null:
			return
	var pos := _car.global_position
	if _has_last_pos and pos.distance_to(_last_car_pos) > respawn_jump_distance:
		var spawn := get_tree().get_first_node_in_group("spawn_point") as Node3D
		if spawn and pos.distance_to(spawn.global_position) < respawn_radius:
			reset_run()
	_last_car_pos = pos
	_has_last_pos = true
