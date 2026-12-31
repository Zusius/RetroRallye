extends Node
## Fahnentore an den Kehren (track.gates): Wer innen abkürzt, muss zurück vor das Tor.
## Außen vorbeirutschen ist erlaubt, das bringt keinen Vorteil. Kind von main.gd.
## Freie Fahrt (def.free): Die Tore sind Wegpunkte. Man muss nur der Reihe nach nah genug heran, von wo ist egal;
## solange einer fehlt, zählt das Ziel nicht.

signal missed(gate_dist: float)

const INNER := 0.5                  ## so weit darf man innen neben der Fahne durch (m)
const OUTER := 40.0
const BEHIND := 12.0                ## so weit hinter dem Tor wieder auf der Straße = abgekürzt
const FAR_BEHIND := 70.0            ## spätestens hier fällt es auch neben der Straße auf
const SHOW_TIME := 2.5
const REACH := 19.0                 ## freie Fahrt: so nah muss man an den Wegpunkt (m)

var next := 0                       ## Nummer des Tors, das als Nächstes dran ist
var missed_t := 0.0                 ## Restzeit der Meldung im HUD
var got_t := 0.0                    ## Restzeit der Meldung "Wegpunkt erreicht"
var _prev := Vector3.INF
var _track: Node3D
var _car: Node3D
var _timer: Node


func _physics_process(delta: float) -> void:
	missed_t = maxf(missed_t - delta, 0.0)
	got_t = maxf(got_t - delta, 0.0)
	if not is_instance_valid(_timer) or not is_instance_valid(_car) or not is_instance_valid(_track):
		_timer = get_tree().get_first_node_in_group("stage_timer")
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
		_track = get_tree().get_first_node_in_group("track") as Node3D
		return
	var ring: bool = _track.def.has("circuit")   # Start und Ziel sind dieselbe Linie: erst nach der letzten Runde zählt sie
	if _timer.state != StageTimer.State.RUNNING:
		next = 0
		_prev = Vector3.INF
		_timer.locked = ring
		return
	if ring:
		_timer.locked = float(_track.project_distance(_car.global_position)) < float(_track.finish_dist) - 100.0
		return
	var at := _track.to_local(_car.global_position)
	if is_open():
		if next < _track.gates.size() and _flat_to(at) < REACH:
			next += 1
			got_t = SHOW_TIME
		_timer.locked = next < _track.gates.size()
		return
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


func is_open() -> bool:
	return is_instance_valid(_track) and _track.def.has("free")


## Nächstes Ziel auf der freien Fahrt (lokal zur Strecke): der nächste Wegpunkt, am Ende die Ziellinie
func goal() -> Vector3:
	return _track.gates[next].xf.origin if next < _track.gates.size() else _track.transform_at(_track.finish_dist).origin


func _flat_to(at: Vector3) -> float:
	var g := goal()
	return Vector2(at.x - g.x, at.z - g.z).length()


func _crossed(gate: Dictionary, from: Vector3, to: Vector3) -> bool:
	var inv: Transform3D = (gate.xf as Transform3D).affine_inverse()
	var a := inv * from
	var b := inv * to
	if a.z < 0.0 or b.z > 0.0 or a.z == b.z:
		return false
	var x := lerpf(a.x, b.x, a.z / (a.z - b.z)) * float(gate.outer)   # + = außen
	return x > -float(gate.span) - INNER and x < OUTER and absf(b.y) < 12.0
