extends Node3D
## Riesiger weicher Heuballen am Ende des Auslaufs. Er fängt das Auto hinter dem
## Ziel auf: staucht sich, rutscht ein Stück mit und federt zurück. Kein harter
## Aufprall, also auch kein Schaden. Steht am Straßenende, -Z = Fahrtrichtung.

const Weather := preload("res://scripts/track/weather.gd")
const RADIUS := 3.2
const HALF_LENGTH := 10.0
const CAR_NOSE := 2.1              ## Abstand Automitte bis Stoßstange
const SQUASH := 3.4                ## so weit drückt er sich zusammen, der Rest ist Rutschen
const STOP_MAX := 11.0             ## Bremsweg bei Höchsttempo

var hay: Material
var band: Material
var _bale: Node3D
var _straw: CPUParticles3D
var _sound: AudioStreamPlayer
var _car: RigidBody3D
var _push := 0.0                   ## wie weit die Vorderseite eingedrückt ist
var _push_v := 0.0
var _decel := 0.0
var _inside := false


func _ready() -> void:
	_bale = Node3D.new()
	add_child(_bale)
	_cylinder(RADIUS, HALF_LENGTH * 2.0, 0.0, hay)
	for x: float in [-5.5, 5.5]:
		_cylinder(RADIUS + 0.04, 1.1, x, band)
	# Notbremse, falls doch einmal etwas durchrutscht
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(HALF_LENGTH * 2.0 + 2.0, 9.0, 2.0)
	cs.shape = box
	cs.position = Vector3(0.0, 4.0, -(STOP_MAX + 2.5))
	wall.add_child(cs)
	add_child(wall)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.07)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.88, 0.72, 0.32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 1.8
	m.distance_fade_max_distance = 3.2
	quad.material = m
	_straw = CPUParticles3D.new()
	_straw.mesh = quad
	_straw.amount = 150
	_straw.lifetime = 1.8
	_straw.one_shot = true
	_straw.explosiveness = 0.85
	_straw.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_straw.emission_box_extents = Vector3(1.6, 0.9, 0.3)
	_straw.direction = Vector3(0.0, 0.9, 0.5)
	_straw.spread = 60.0
	_straw.gravity = Vector3(0, -6, 0)
	_straw.angle_max = 360.0
	_straw.emitting = false
	add_child(_straw)
	_sound = AudioStreamPlayer.new()
	_sound.stream = _whump()
	_sound.bus = &"Impacts"
	add_child(_sound)
	_shape_bale()


func _cylinder(r: float, length: float, x: float, m: Material) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 14
	c.rings = 1
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.rotation.z = PI * 0.5
	mi.position.x = x
	_bale.add_child(mi)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as RigidBody3D
		if _car == null:
			return
	var at := to_local(_car.global_position)
	var nose := -at.z + CAR_NOSE
	var ahead := -global_basis.z
	var inside := nose > 0.0 and nose < STOP_MAX + 6.0 and absf(at.x) < HALF_LENGTH + 1.0 and at.y < 8.0
	if inside:
		var v := _car.linear_velocity
		var into := v.dot(ahead)
		if not _inside:
			# Verzögerung so, dass das Auto nach einem zum Tempo passenden Weg steht
			_decel = into * into / (2.0 * clampf(into * 0.26, 1.0, STOP_MAX - 0.5)) if into > 1.0 else 20.0
			if into > 4.0:
				_burst(at, into)
		var side := (v - ahead * into) * exp(-5.0 * delta)
		side.y = minf(side.y, 0.5)
		if into > 0.0:
			into = maxf(into - _decel * delta, 0.0)
			if nose > STOP_MAX:
				into = 0.0
		_car.linear_velocity = side + ahead * into
		_car.angular_velocity *= exp(-7.0 * delta)
		_push_v = 0.0
		_push = maxf(nose, 0.0)
	elif _push != 0.0 or _push_v != 0.0:
		# Federt gemächlich zurück und wackelt nach
		_push_v += (-22.0 * _push - 3.2 * _push_v) * delta
		_push += _push_v * delta
		if absf(_push) < 0.01 and absf(_push_v) < 0.05:
			_push = 0.0
			_push_v = 0.0
	_inside = inside
	_shape_bale()


func _shape_bale() -> void:
	var c := clampf(_push, -0.6, SQUASH)
	var depth := 2.0 * RADIUS - c
	_bale.scale = Vector3(1.0, 1.0 + 0.05 * c, depth / (2.0 * RADIUS))
	_bale.position = Vector3(0.0, RADIUS * _bale.scale.y - 0.15, -(maxf(_push, c) + depth * 0.5))


func _burst(at: Vector3, speed: float) -> void:
	_straw.position = Vector3(at.x, 1.2, 0.2)
	_straw.initial_velocity_min = 2.0
	_straw.initial_velocity_max = clampf(speed * 0.28, 4.0, 11.0)
	_straw.restart()
	_sound.volume_db = lerpf(-10.0, 2.0, clampf(speed / 35.0, 0.0, 1.0))
	_sound.play()


## Dumpfes "Wumpf" mit raschelndem Stroh.
static func _whump() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var s := PackedFloat32Array()
	s.resize(20000)
	var lp := 0.0
	var hp := 0.0
	var ph := 0.0
	for i in s.size():
		var t := i / 22050.0
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.3
		hp += (lp - hp) * 0.12
		ph += lerpf(70.0, 38.0, clampf(t / 0.2, 0.0, 1.0)) / 22050.0
		s[i] = sin(ph * TAU) * exp(-t * 11.0) * minf(t / 0.01, 1.0) * 0.8 + (lp - hp) * exp(-t * 5.0) * minf(t / 0.03, 1.0) * 0.6
	return Weather.to_wav(s, false)
