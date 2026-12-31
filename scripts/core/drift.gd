extends Node
## Drift-Modus: zählt Punkte nach Tempo und Winkel. Solange das Auto quer steht, wächst der laufende Drift. Gutgeschrieben
## wird er, sobald es sauber wieder geradeaus fährt; wer anschlägt oder abfliegt, verliert ihn.
##   Überdreht: Die Punkte gibt es trotzdem, nur der Faktor ist weg. Ein ganzer 360 bringt Extrapunkte und der Drift läuft weiter.
##   Driftzone (gelbes Feld außen am Kurvenausgang): doppelte Punkte, solange das Heck im Feld ist.
##   Scheitel (Kegel innen): Extrapunkte, je näher die Nase daran vorbeizieht.
##   Kette: Jede Kurve, die man im selben Drift mitnimmt, erhöht den Faktor bis MAX_CHAIN.
## Gezählt wird nur, solange es auf der Strecke vorangeht (LOOSE, PER_METER). Der beste Lauf geht in die Online-Bestenliste.
## Alle fahren dasselbe Auto (KIT), ohne Schaden und ohne Ghosts. Ablauf in main.gd, Anzeige in drift_hud.gd.

const DriftTracks := preload("res://scripts/track/drift_tracks.gd")
const Online := preload("res://scripts/save/online.gd")
const KIT := {"car": "d36"}
const PATH := "user://drift.json"
const KEEP := 5                      ## so viele Läufe je Strecke bleiben in der Liste
const MIN_KMH := 22.0
const FULL_ANGLE := 50.0             ## mehr Winkel bringt nicht mehr Punkte
const SPIN_ANGLE := 105.0            ## ab hier zeigt die Nase nicht mehr nach vorn, das Auto dreht sich (Grad zur Strecke)
const OVER_ANGLE := 70.0             ## so quer steht man im Drift nie: Wer jetzt anschlägt, war schon beim Überdrehen (Grad)
const FULL_TURN := 320.0             ## so weit herum zählt als 360, den Rest dreht es beim Weiterfahren
const TURN_BONUS := 500
const TURN_GAP := 80.0               ## der nächste 360 zählt erst so viele Meter weiter, sonst lohnte sich Kreiseln auf der Stelle
const TURN_HOLD := 2.6               ## nach einem 360 ist das Auto langsam: so lange darf es dauern, wieder quer zu kommen (s)
const SPIN_REST := 0.8               ## so lange steht es verdreht da, bis abgerechnet wird (s)
const SPIN_RATE := 35.0              ## langsamer dreht es sich nicht mehr von allein weiter (Grad/s)
const LOOSE := 60.0                  ## so viele Meter Drift zählen, ohne dass es auf der Strecke vorangeht: genug für jeden 360 ...
const PER_METER := 1.6               ## ... und so viele kommen je neuem Streckenmeter dazu, denn außen herum ist es weiter
const RATE := 1.5                    ## Punkte je Sekunde = Tempo × sin(Winkel) × RATE
const ZONE_BONUS := 2.0
const HOLD := 1.3                    ## so lange darf es beim Umsetzen geradeaus gehen (s)
const MAX_CHAIN := 5
const CLIPS := [[0.9, 300, "SCHEITEL PERFEKT"], [2.0, 150, "SCHEITEL"]]   ## Abstand der Nase zu den Kegeln (m)
const ZONE_FULL := 0.6               ## Anteil einer Zone, den das Heck darin sein muss, damit sie als getroffen zählt
const CRASH := 3.0                   ## Aufprall (m/s), der den Drift kostet
const OFF_ROAD := 1.7                ## so weit neben dem Rand ist die Strecke verlassen (m)
const SHOW_TIME := 1.6
const CHEERS := [[2500, "IRRE!"], [800, "STARK!"], [0, "SAUBER!"]]   ## Ausruf zu einem beendeten Drift, je nach Punkten
## Noten gelten für eine Runde von GRADE_LAP Metern; auf längeren Strecken braucht es entsprechend mehr
const GRADE_LAP := 1300.0
const GRADES := [[45000, "S"], [28000, "A"], [16000, "B"], [8000, "C"], [0, "D"]]

static var path := PATH              ## Tests schreiben woanders hin

var running := 0.0                   ## Punkte des laufenden Drifts, noch ohne Faktor
var chain := 1
var hold := 0.0                      ## Restzeit, bis der Drift endet; HOLD = steht gerade quer
var angle := 0.0                     ## Winkel des Autos gerade (Grad, ohne Vorzeichen)
var in_zone := false
var spinning := false                ## Nase zeigt gerade nicht nach vorn
var turned := 0.0                    ## Drehung gegenüber der Strecke, über 180 hinaus gezählt (Grad)
var total := 0
var record := 0                      ## bester Lauf vor diesem
var best_drift := 0
var zones_hit := 0
var clips_hit := 0
var finished := false
var place := -1                      ## Platz in der eigenen Liste nach dem Ziel, -1 = nicht darin
var online_place := 0                ## Platz online, sobald der Server geantwortet hat; 0 = nichts zeigen
var notes: Array[Dictionary] = []    ## Meldungen für die Anzeige: {text, points, good, t}
var _corner := {}                    ## Nummer der Kurve über alle Runden -> {t, zone, clip}
var _off_t := 0.0
var _rel := 0.0                      ## Nase gegenüber der Strecke im letzten Tick (Grad)
var _rest_t := 0.0
var _over_t := 0.0                   ## Restzeit, in der ein Anschlag noch zum Überdrehen gehört
var _last_turn := -INF               ## Lauflänge des letzten 360
var _last_d := 0.0
var _front := 0.0                    ## so weit war das Auto in diesem Lauf schon
var _loose := LOOSE                  ## Vorrat an Metern, die noch zählen
var _car: RigidBody3D
var _track: Node3D
var _timer: StageTimer


static func is_track(id: String) -> bool:
	return DriftTracks.has(id)


static func runs(id: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = JSON.parse_string(f.get_as_text()) if f else null
	var list: Variant = data.get(id, []) if data is Dictionary else []
	return list.filter(func(e: Variant) -> bool: return e is Dictionary and e.get("points") is float) if list is Array else []


static func grade(points: int, lap := GRADE_LAP) -> String:
	for g: Array in GRADES:
		if points >= int(g[0]) * lap / GRADE_LAP:
			return g[1]
	return "D"


## 1234567 -> "1.234.567"
static func dots(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out


func _ready() -> void:
	add_to_group("drift_score")
	Online.of(get_tree()).submitted.connect(func(stage: String, at: int, _all: int) -> void:
		if _track and stage == _track.stage_id:
			online_place = at)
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
		_timer.run_finished.connect(_on_finished.unbind(4))
	_clear()


func _clear() -> void:
	running = 0.0
	chain = 1
	hold = 0.0
	total = 0
	best_drift = 0
	zones_hit = 0
	clips_hit = 0
	finished = false
	place = -1
	online_place = 0
	_front = 0.0
	_loose = LOOSE
	in_zone = false
	notes.clear()
	_corner.clear()
	_off_t = 0.0
	_last_d = 0.0
	spinning = false
	turned = 0.0
	_rest_t = 0.0
	_over_t = 0.0
	_last_turn = -INF
	var list := runs(_track.stage_id) if _track else []
	record = int(list[0].points) if not list.is_empty() else 0


## Was der laufende Drift gerade wert ist
func value() -> int:
	return roundi(running) * chain


func is_running() -> bool:
	return running > 0.0


func _physics_process(delta: float) -> void:
	for k in range(notes.size() - 1, -1, -1):
		notes[k].t -= delta
		if notes[k].t <= 0.0:
			notes.remove_at(k)
	in_zone = false
	angle = absf(_car.slip_angle_deg) if _car and _car.speed_kmh > MIN_KMH else 0.0
	if _timer == null or _car == null or _timer.state != StageTimer.State.RUNNING:
		return
	var at := _track.to_local(_car.global_position)
	var q: Dictionary = _track.nearest(at.x, at.z)
	if spinning:   # ein 360 darf über den Rand gehen
		_off_t = 0.0
	else:
		_off_t = _off_t + delta if float(q.dist) > float(q.half_width) + OFF_ROAD else 0.0
	if _off_t > 0.35:
		lose("ABGEFLOGEN")
		return
	var d: float = q.along
	_check_spin(d, delta)
	var on: bool = _car.is_drifting and _car.speed_kmh > MIN_KMH and _car.is_grounded \
			and (running > 0.0 or absf(_rel) < SPIN_ANGLE)   # ein neuer Drift fängt mit der Nase nach vorn an
	_check_corner(d, delta, on)
	if d > _front:
		_loose = minf(_loose + (d - _front) * PER_METER, LOOSE)
		_front = d
	if on:
		if _loose > 0.0 and _loose <= _car.speed_kmh / 3.6 * delta:
			_say("FAHR WEITER", 0, false)
		_loose = maxf(_loose - _car.speed_kmh / 3.6 * delta, 0.0)
		hold = HOLD
	if on and _loose > 0.0:
		running += _car.speed_kmh * sin(deg_to_rad(minf(angle, FULL_ANGLE))) * RATE * (ZONE_BONUS if in_zone else 1.0) * delta
	elif running > 0.0 and not spinning and not on:
		hold -= delta
		if hold <= 0.0:
			_bank()
	_last_d = d


## Zählt, wie weit sich das Auto gegenüber der Strecke gedreht hat. Einmal ganz herum gibt Extrapunkte; bleibt es verdreht
## stehen, wird ohne Faktor abgerechnet. Wer es rechtzeitig abfängt, driftet einfach weiter.
func _check_spin(d: float, delta: float) -> void:
	var nose := _track.global_basis.inverse() * -_car.global_basis.z
	var way: Vector3 = _track.forwards[_track._index_at(d)]
	var rel := rad_to_deg(Vector2(way.x, way.z).angle_to(Vector2(nose.x, nose.z)))
	var step := wrapf(rel - _rel, -180.0, 180.0)
	_rel = rel
	if running <= 0.0:   # gezählt wird ab dem Anfang des Drifts
		turned = rel
		spinning = false
		_over_t = 0.0
		return
	turned += step
	_over_t = 0.4 if maxf(absf(turned), angle) > OVER_ANGLE else maxf(_over_t - delta, 0.0)
	if absf(turned) > FULL_TURN:
		turned -= 360.0 * signf(turned)
		spinning = false
		hold = maxf(hold, TURN_HOLD)
		_off_t = -TURN_HOLD   # auch zurück auf die Straße braucht es einen Moment
		if d - _last_turn > TURN_GAP:
			_last_turn = d
			running += TURN_BONUS
			_say("360", TURN_BONUS, true)
		return
	spinning = absf(turned) > SPIN_ANGLE
	_rest_t = _rest_t + delta if spinning and absf(step) / delta < SPIN_RATE else 0.0
	if _rest_t > SPIN_REST:
		_pay_spin()


## Überdreht: Die Punkte sind sicher, der Faktor ist weg
func _pay_spin() -> void:
	chain = 1
	spinning = false
	_rest_t = 0.0
	_bank("ÜBERDREHT")


## Zone und Scheitel der Kurve, in der das Auto gerade ist
func _check_corner(d: float, delta: float, on: bool) -> void:
	var lap: float = _track.lap
	var x := fposmod(d, lap)
	var round_nr := floori(d / lap)
	for k in _track.def.corners.size():
		var z: Dictionary = _track.def.corners[k]
		if x < float(z.apex) - 12.0 or x > float(z.to) + 12.0:
			continue
		var key: int = round_nr * 100 + k
		if not _corner.has(key):
			_corner[key] = {"in": 0.0, "clip": false, "done": false}
		var c: Dictionary = _corner[key]
		if x >= float(z.from) and x <= float(z.to) and on and _tail_side(float(z.side)):
			in_zone = true
			c.in += maxf(d - _last_d, 0.0) if _last_d > 0.0 else 0.0
		if x >= float(z.apex) and not c.clip:
			c.clip = true
			if on and x < float(z.apex) + 6.0:
				_check_clip(z)
		if x > float(z.to) and not c.done:
			c.done = true
			if float(c.in) > (float(z.to) - float(z.from)) * ZONE_FULL:
				zones_hit += 1
				_say("ZONE", 0, true)
			if running > 0.0 and chain < MAX_CHAIN:
				chain += 1


## Heck im gelben Feld außen? side = +1: außen ist rechts
func _tail_side(side: float) -> bool:
	var p := _track.to_local(_car.to_global(Vector3(0, 0, 1.5)))
	var q: Dictionary = _track.nearest(p.x, p.z)
	return float(q.side) == side and float(q.dist) > float(q.half_width) - 3.3 and float(q.dist) < float(q.half_width) + 1.2


func _check_clip(z: Dictionary) -> void:
	var p := _track.to_local(_car.to_global(Vector3(0, 0, -1.9)))
	var q: Dictionary = _track.nearest(p.x, p.z)
	var gap := absf(float(q.half_width) + 0.6 - float(q.dist) * (1.0 if float(q.side) != float(z.side) else -1.0))
	for c: Array in CLIPS:
		if gap < float(c[0]):
			running += int(c[1])
			clips_hit += 1
			_say(c[2], c[1], true)
			return


func _bank(why := "") -> void:
	var points := value()
	running = 0.0
	hold = 0.0
	chain = 1
	total += points
	best_drift = maxi(best_drift, points)
	if points >= 50:   # Kleinkram zählt mit, ist aber keine Meldung wert
		_say(why if why != "" else _cheer(points), points, true)


static func _cheer(points: int) -> String:
	for c: Array in CHEERS:
		if points >= int(c[0]):
			return c[1]
	return ""


## Laufender Drift ist weg, z. B. nach einem Anschlag. Wer sich vorher überdreht hat, bekommt die Punkte noch.
func lose(why := "VERLOREN") -> void:
	if spinning or _over_t > 0.0:
		_pay_spin()
		return
	if running > 40.0:
		_say(why, -value(), false)
	running = 0.0
	hold = 0.0
	chain = 1


func _say(text: String, points: int, good: bool) -> void:
	notes.append({"text": text, "points": points, "good": good, "t": SHOW_TIME})
	if notes.size() > 3:
		notes.pop_front()


func _on_collided(body: Node, _p: Vector3, _n: Vector3, speed: float) -> void:
	if body is StaticBody3D and speed > CRASH:
		lose("ANGESCHLAGEN")


func _on_finished() -> void:
	_bank()
	finished = true
	if total <= 0:
		return
	Online.of(get_tree()).submit(_track.stage_id, {"points": total, "time_ms": roundi(_timer.elapsed_seconds() * 1000.0),
		"assisted": _car.assists_used != Vector2.ZERO})
	var list := runs(_track.stage_id)
	var own := {"points": float(total), "drift": float(best_drift), "zones": float(zones_hit), "clips": float(clips_hit), "assisted": _car.assists_used != Vector2.ZERO, "date": Time.get_date_string_from_system()}
	list.append(own)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.points > b.points)
	place = list.find(own)
	if place >= KEEP:
		place = -1
	_save(_track.stage_id, list.slice(0, KEEP))


static func _save(id: String, list: Array) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = JSON.parse_string(f.get_as_text()) if f else {}
	f = null
	if not data is Dictionary:
		data = {}
	data[id] = list
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		push_warning("Drift: %s lässt sich nicht schreiben" % path)
		return
	out.store_string(JSON.stringify(data))
