extends Node3D
## Reparatur im Teamzelt als kurze Zeitraffer-Szene: Auto auf der Hebebühne (car_lift.gd) hoch, je Teil eine
## Einstellung (Motorhaube auf, Räder ab, Funken, Ausbeulen), Auto runter. Läuft als Kind des
## Serviceplatzes, Ursprung = Auto. Alles nur Optik; den Schaden rechnet rally.gd.

signal part_done(part: String)
signal finished

const Weather := preload("res://scripts/track/weather.gd")
const EngineBay := preload("res://scripts/car/engine_bay.gd")
const Kit := preload("res://scripts/car/car_kit.gd")
const LIFT := 0.34
const MOVE_TIME := 1.1               ## Heben und Senken
const REACH := 0.35                  ## Anteil davon, bis die Bühne am Auto anliegt
## Kamera (Platz, Blickpunkt), Arbeitsstellen für Funken, Mannschaft {Nummer -> Platz}
const SHOTS := {
	"engine": {"cam": Vector3(1.80, 1.80, -3.25), "look": Vector3(0.02, 0.30, -1.22), "work": [Vector3(0.26, 0.10, -1.35), Vector3(-0.28, 0.10, -1.2)],
		"crew": {0: Vector3(-1.45, 0, -1.9), 3: Vector3(-1.45, 0, -0.9), 1: Vector3(1.7, 0, 0.4), 2: Vector3(1.7, 0, 1.6)}},
	"steering": {"cam": Vector3(3.3, 0.35, -3.3), "look": Vector3(0.7, -0.15, -1.1), "work": [Vector3(0.75, -0.2, -1.25), Vector3(-0.75, -0.2, -1.25)],
		"wheels": [0, 1], "crew": {1: Vector3(1.35, 0, -0.55), 2: Vector3(-1.5, 0, -1.3), 0: Vector3(-0.3, 0, -2.9), 3: Vector3(-1.7, 0, 0.6)}},
	"suspension": {"cam": Vector3(3.3, 0.35, 3.3), "look": Vector3(0.7, -0.15, 1.1), "work": [Vector3(0.75, -0.2, 1.3), Vector3(-0.75, -0.2, 1.3)],
		"wheels": [2, 3], "crew": {1: Vector3(1.35, 0, 0.6), 2: Vector3(-1.5, 0, 1.3), 0: Vector3(0.2, 0, 2.9), 3: Vector3(-1.7, 0, -0.6)}},
	"body": {"cam": Vector3(3.5, 0.9, -2.2), "look": Vector3(0.2, 0.0, -0.3), "work": [Vector3(0.85, 0.05, -1.5), Vector3(0.85, 0.05, 0.9)],
		"crew": {0: Vector3(1.45, 0, 0.9), 3: Vector3(0.2, 0, -2.7), 1: Vector3(-1.6, 0, -1.2), 2: Vector3(-1.6, 0, 1.2)}},
}
## Heben und Senken: alle einen Schritt zurück, freier Blick auf die Bühne
const MOVING := {"cam": Vector3(4.05, 0.40, -2.75), "look": Vector3(0.05, -0.10, -0.25),
	"crew": {0: Vector3(-1.6, 0, -2.3), 3: Vector3(-1.9, 0, -0.5), 1: Vector3(-1.7, 0, 1.3), 2: Vector3(1.7, 0, 2.3)}}

var part := ""                       ## gerade in Arbeit, "" = Heben oder Senken
var minutes_done := 0.0              ## Minuten insgesamt, läuft hoch
var progress := 0.0                  ## 0..1 im laufenden Teil
var steps: Array = []                ## [Teil, Minuten, Sekunden]
var _car: Node3D
var _visual: Node3D
var _cam: Camera3D
var _park: Node3D
var _i := -1                         ## -1 = Heben, steps.size() = Senken
var _t := 0.0
var _before := 0
var _loose: Array = []               ## [Rad im Bild, echtes Rad, Platz am Auto, Seite]
var _bay: EngineBay                  ## offener Motorraum
var _sparks: CPUParticles3D
var _sound: AudioStreamPlayer
var _next_sound := 0.0
var _wrench: AudioStreamWAV
var _clank: AudioStreamWAV


func begin(car: Node3D, park: Node3D, cam: Camera3D, plan: Dictionary) -> void:
	_car = car
	_park = park
	_cam = cam
	_visual = car.get_node("Visual")
	for p: String in SHOTS:
		if int(plan.get(p, 0)) > 0:
			steps.append([p, int(plan[p]), 1.5 + 0.13 * int(plan[p])])
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_wrench = _make_wrench()
	_clank = _make_clank()
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"Impacts"
	add_child(_sound)
	_sparks = _make_sparks()
	add_child(_sparks)
	_park.place_crew(MOVING.crew)
	_frame(0.0)


## Alles sofort fertig
func skip() -> void:
	while _i < steps.size():
		_next()
	_end()


func _process(delta: float) -> void:
	if _i > steps.size():
		return
	_t += delta
	var length: float = MOVE_TIME if part == "" else steps[_i][2]
	progress = clampf(_t / length, 0.0, 1.0)
	var up := 1.0
	if _i < 0:
		up = progress
	elif _i == steps.size():
		up = 1.0 - progress
	_lift_to(up)
	if part != "":
		minutes_done = _before + int(steps[_i][1]) * progress
		_work(delta)
	_frame(delta)
	if _t >= length:
		if _i == steps.size():
			_end()
		else:
			_next()


func _next() -> void:
	if part != "":
		_before += int(steps[_i][1])
		minutes_done = _before
		_put_back()
		part_done.emit(part)
	_i += 1
	_t = 0.0
	progress = 0.0
	part = steps[_i][0] if _i < steps.size() else ""
	_sparks.emitting = false
	if part == "":
		_play(_clank, 0.7)
		_park.place_crew(MOVING.crew)
		return
	var shot := _shot(part)
	_park.place_crew(shot.crew)
	for w: int in shot.get("wheels", []):
		_take_wheel(w)
	_sparks.amount = 10 if part == "engine" else 40   # sonst sieht man vor Funken den Motor nicht
	if part == "engine":
		_open_hood()
	_next_sound = 0.0


func _end() -> void:
	_i = steps.size() + 1
	_lift_to(0.0)
	finished.emit()


## t 0..1: erst fahren die Platten ans Auto, dann geht es mit hoch
func _lift_to(t: float) -> void:
	_visual.position.y = LIFT * smoothstep(REACH, 1.0, t)
	if t > 0.0:
		_park.lift.raise(_visual, smoothstep(0.0, REACH, t))
	else:
		_park.lift.rest()


## Funken, Räder und Haube im laufenden Teil
func _work(delta: float) -> void:
	var out := smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
	for e: Array in _loose:
		var node: Node3D = e[0]
		var home: Vector3 = e[2]
		node.position = home + Vector3(float(e[3]) * 0.95 * out, LIFT - 0.36 * out, 0.0)
		node.rotation.x = 4.0 * out
	if is_instance_valid(_bay):
		_bay.lid.rotation.x = _bay.open_angle(smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.88, 1.0, progress)))
	var busy := progress > 0.2 and progress < 0.82
	var spots: Array = _shot(part).work
	_sparks.position = spots[int(_t * 1.6) % spots.size()] + Vector3.UP * LIFT
	_sparks.emitting = busy and fmod(_t, 0.6) < 0.38
	_next_sound -= delta
	if _next_sound <= 0.0:
		_next_sound = 0.42
		var hammer := part == "body" or (part == "engine" and int(_t / 0.42) % 2 == 1)
		_play(_clank if hammer else _wrench, randf_range(0.9, 1.15))


func _frame(_delta: float) -> void:
	var shot := _shot(part)
	var drift := (_t - 1.0) * 0.16
	var at: Vector3 = shot.cam + Vector3(-drift, 0.05 * drift, drift * 0.5)
	_cam.global_position = to_global(at)
	_cam.look_at(to_global(shot.look), Vector3.UP)


func _take_wheel(w: int) -> void:
	var real: Node3D = _car._wheels[w].spin_node
	var copy := real.duplicate() as Node3D
	add_child(copy)
	real.visible = false
	_loose.append([copy, real, to_local(real.global_position) - Vector3.UP * LIFT, -1.0 if w % 2 == 0 else 1.0])


func _put_back() -> void:
	for e: Array in _loose:
		(e[0] as Node3D).queue_free()
		(e[1] as Node3D).visible = true
	_loose.clear()
	if is_instance_valid(_bay):
		_bay.restore()
	_bay = null
	_smoke(true)


func _open_hood() -> void:
	_smoke(false)   # der Qualm stünde genau vor dem Motor
	var car: String = _car.kit.get("car", "falke")
	if EngineBay.has_lid(car):   # beim Skorpion liegt der Motor sowieso offen
		_bay = EngineBay.new()
		_bay.open(_visual, car)


func _smoke(on: bool) -> void:
	(_visual.get_node("Body/Smoke") as Node3D).visible = on


func _shape() -> Dictionary:
	return Kit.CARS[_car.kit.get("car", "falke")].shape


## Einstellung für ein Teil, "" = Heben und Senken; beim Mittelmotor steht für den Motor alles hinten statt vorn
func _shot(p: String) -> Dictionary:
	var s: Dictionary = SHOTS.get(p, MOVING)
	var up := Vector3.UP * float(_shape().get("eye", 0.0))
	if up != Vector3.ZERO:   # hohes Auto: alles entsprechend höher
		s = s.duplicate()
		s.cam += up * 1.5
		s.look += up
		if p == "engine" or p == "body":
			s.work = s.work.map(func(v: Vector3) -> Vector3: return v + up)
	if p != "engine" or not _shape().mid:
		return s
	var back := Vector3(1, 1, -1)
	var out := {"cam": s.cam * back + Vector3.UP * 0.35, "look": s.look * back, "work": s.work.map(func(v: Vector3) -> Vector3: return v * back), "crew": {}}
	for i: int in s.crew:
		out.crew[i] = s.crew[i] * back
	return out


func _make_sparks() -> CPUParticles3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(1.0, 0.78, 0.25)
	q.material = m
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = 40
	p.lifetime = 0.5
	p.direction = Vector3(0.6, 0.8, -0.2)
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9, 0)
	p.emitting = false
	return p


func _play(s: AudioStreamWAV, pitch: float) -> void:
	_sound.stream = s
	_sound.pitch_scale = pitch
	_sound.play()


## Schlagschrauber: Rattern mit surrendem Ton
static func _make_wrench() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var s := PackedFloat32Array()
	s.resize(7700)
	var ph := 0.0
	var lp := 0.0
	for i in s.size():
		var t := i / 22050.0
		ph += lerpf(120.0, 210.0, minf(t / 0.12, 1.0)) / 22050.0
		var hit := exp(-fmod(t * 34.0, 1.0) * 5.0)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.45
		var env := minf(t / 0.01, 1.0) * minf((0.349 - t) / 0.05, 1.0)
		s[i] = (lp * hit * 0.55 + (fmod(ph, 1.0) - 0.5) * 0.28) * env
	return Weather.to_wav(s, false)


## Hammer auf Blech
static func _make_clank() -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(6600)
	for i in s.size():
		var t := i / 22050.0
		var v := 0.0
		for k: Array in [[640.0, 14.0, 0.35], [1510.0, 20.0, 0.25], [2430.0, 30.0, 0.18], [130.0, 28.0, 0.4]]:
			v += sin(TAU * k[0] * t) * exp(-t * k[1]) * k[2]
		s[i] = v * minf(t / 0.001, 1.0) * 0.8
	return Weather.to_wav(s, false)
