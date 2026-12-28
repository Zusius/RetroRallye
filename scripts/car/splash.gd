extends Node3D
## Wasser am Auto: Platscher beim Durchfahren von Wasser (Tropfen und Geräusch)
## und Gischt hinter den Rädern auf nassem Untergrund. Reine Optik und Ton;
## den Grip der nassen Reifen rechnet car.gd.

const Weather := preload("res://scripts/track/weather.gd")
const MIN_SPEED := 8.0            ## km/h, darunter spritzt nichts

var _car: Node3D
var _burst: Array[CPUParticles3D] = []
var _spray: Array[CPUParticles3D] = []
var _sound: AudioStreamPlayer
var _was_in := false
var _wheel_in: Array[bool] = [false, false, false, false]
var _cool := 0.0


func _ready() -> void:
	_car = get_parent() as Node3D
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Richtungen unten sind Weltrichtungen, das Auto darf sie nicht mitdrehen
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in 4:
		# Schwall: alles in einem kurzen Stoß, sonst ist das Auto vor den Tropfen durch
		var p := _emitter(90, 0.8, 0.15, Color(0.80, 0.90, 0.97, 0.95), 4.0, 8.0)
		p.one_shot = true
		p.explosiveness = 0.75
		_burst.append(p)
		_spray.append(_emitter(22, 0.45, 0.10, Color(0.75, 0.80, 0.84, 0.55), 1.2, 3.0))
	_sound = AudioStreamPlayer.new()
	_sound.stream = _splash_sound()
	_sound.bus = &"Surface"
	add_child(_sound)


func _emitter(amount: int, life: float, size: float, c: Color, vmin: float, vmax: float) -> CPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	quad.material = m
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.spread = 32.0
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _process(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)
	var speed: float = _car.speed_kmh
	var b := _car.global_basis
	var any := false
	for i in 4:
		var w: Object = _car._wheels[i]
		var side := -1.0 if w.left else 1.0
		var at: Vector3 = w.contact + Vector3.UP * 0.1
		var in_water: bool = w.grounded and w.in_water and speed > MIN_SPEED
		any = any or in_water
		# Beim Eintauchen: Fächer zur Seite und nach oben, vom Tempo des Autos mitgenommen
		_burst[i].global_position = at
		if in_water and not _wheel_in[i]:
			var k := clampf(speed / 100.0, 0.15, 1.0)
			var push: Vector3 = b.x * side * lerpf(2.0, 5.5, k) + Vector3.UP * lerpf(2.5, 6.0, k) + _car.linear_velocity * 0.75
			_burst[i].direction = push.normalized()
			_burst[i].spread = 14.0
			_burst[i].initial_velocity_min = push.length() * 0.75
			_burst[i].initial_velocity_max = push.length() * 1.15
			_burst[i].restart()
		_wheel_in[i] = in_water
		_spray[i].global_position = at
		_spray[i].direction = (b.z + Vector3.UP * 0.7 + b.x * side * 0.3).normalized()
		_spray[i].emitting = w.grounded and speed > 35.0 and String(w.surface).ends_with("_wet")
	if any and not _was_in and _cool <= 0.0:
		_cool = 0.35
		_sound.volume_db = lerpf(-8.0, 4.0, clampf(speed / 90.0, 0.0, 1.0))
		_sound.pitch_scale = randf_range(0.9, 1.1)
		_sound.play()
	_was_in = any


## Platscher: kurzer dumpfer Schlag, dann Rauschen, das heller wird und abtropft.
static func _splash_sound() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var s := PackedFloat32Array()
	s.resize(17600)
	var lp := 0.0
	var low := 0.0
	for i in s.size():
		var t := i / 22050.0
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * lerpf(0.18, 0.55, clampf(t / 0.3, 0.0, 1.0))
		low += (lp - low) * 0.04
		var env := minf(t / 0.012, 1.0) * exp(-t * 5.5)
		s[i] = (lp - low) * env * 1.1 + low * exp(-t * 14.0) * 2.2
	return Weather.to_wav(s, false)
