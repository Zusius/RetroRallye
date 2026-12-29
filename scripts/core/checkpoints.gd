extends Node
## Fahnentore an den Kehren (track.gates): Wer innen abkürzt, muss zurück vor das Tor.
## Außen vorbeirutschen ist erlaubt, das bringt keinen Vorteil. Kind von main.gd.

signal missed(gate_dist: float)

const INNER := 0.5                  ## so weit darf man innen neben der Fahne durch (m)
const OUTER := 40.0
const BEHIND := 12.0                ## so weit hinter dem Tor wieder auf der Straße = abgekürzt
const FAR_BEHIND := 70.0            ## spätestens hier fällt es auch neben der Straße auf
const SHOW_TIME := 2.5

var next := 0                       ## Nummer des Tors, das als Nächstes dran ist
var missed_t := 0.0                 ## Restzeit der Meldung im HUD
var _prev := Vector3.INF
var _track: Node3D
var _car: Node3D
var _timer: Node


func _physics_process(delta: float) -> void:
	missed_t = maxf(missed_t - delta, 0.0)
	if not is_instance_valid(_timer) or not is_instance_valid(_car) or not is_instance_valid(_track):
		_timer = get_tree().get_first_node_in_group("stage_timer")
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_track = get_tree().get_first_node_in_group("track") as Node3D
		return
	if _timer.state != StageTimer.State.RUNNING:
		next = 0
		_prev = Vector3.INF
		return
	var at := _track.to_local(_car.global_position)
	var from := _prev
	_prev = at
	if next >= _track.gates.size():
		return
	var gate: Dictionary = _track.gates[next]
	if from.distance_to(at) < 5.0 and _crossed(gate, from, at):
		next += 1
		return
	var q: Dictionary = _track.nearest(at.x, at.z)
	var past := float(q.along) - float(gate.dist)
	if past > FAR_BEHIND or (past > BEHIND and float(q.dist) < float(q.half_width) + 0.5):
		missed_t = SHOW_TIME
		_prev = Vector3.INF
		missed.emit(gate.dist)


func _crossed(gate: Dictionary, from: Vector3, to: Vector3) -> bool:
	var inv: Transform3D = (gate.xf as Transform3D).affine_inverse()
	var a := inv * from
	var b := inv * to
	if a.z < 0.0 or b.z > 0.0 or a.z == b.z:
		return false
	var x := lerpf(a.x, b.x, a.z / (a.z - b.z)) * float(gate.outer)   # + = außen
	return x > -float(gate.span) - INNER and x < OUTER and absf(b.y) < 12.0
