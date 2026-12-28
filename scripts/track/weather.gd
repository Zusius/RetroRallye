extends Node3D
## Himmel, Licht und Regen je Zustand der Etappe. Wird vom TrackBuilder angehängt;
## Winter lässt die Grundeinstellung aus main.tscn unverändert.

const SynthUtil := preload("res://scripts/audio/synth_util.gd")
const LOOK := {
	"sommer": {"top": Color(0.24, 0.47, 0.80), "horizon": Color(0.74, 0.84, 0.92), "fog": Color(0.70, 0.80, 0.89),
		"density": 0.50, "far": 2800.0, "sun": Color(1.0, 0.93, 0.80), "energy": 1.25, "ambient": 1.0},
	"regen": {"top": Color(0.33, 0.37, 0.42), "horizon": Color(0.55, 0.59, 0.62), "fog": Color(0.53, 0.57, 0.60),
		"density": 0.88, "far": 1300.0, "sun": Color(0.80, 0.86, 0.95), "energy": 0.40, "ambient": 1.05},
}

var condition := "winter"
var _rain: GPUParticles3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if LOOK.has(condition):
		_apply_look.call_deferred(LOOK[condition])
	if condition == "regen":
		_build_rain()


func _apply_look(look: Dictionary) -> void:
	var world := get_viewport().find_child("World", true, false)
	if world == null:
		return
	for n in world.get_children():
		if n is WorldEnvironment:
			# Kopie: Die Ressource der Szene bleibt für den nächsten Zustand heil
			var env := (n as WorldEnvironment).environment.duplicate(true) as Environment
			var sky := env.sky.sky_material as ProceduralSkyMaterial
			sky.sky_top_color = look.top
			sky.sky_horizon_color = look.horizon
			sky.ground_horizon_color = look.horizon
			env.fog_light_color = look.fog
			env.fog_density = look.density
			env.fog_depth_end = look.far
			env.ambient_light_energy = look.ambient
			n.environment = env
		elif n is DirectionalLight3D:
			n.light_color = look.sun
			n.light_energy = look.energy


func _build_rain() -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3(0.022, 0.75, 0.022)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.80, 0.87, 0.94, 0.38)
	# Tropfen direkt vor der Kamera ausblenden, sie wären dicke Balken
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 2.5
	m.distance_fade_max_distance = 6.0
	drop.material = m
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20.0, 5.0, 26.0)
	pm.direction = Vector3(0.05, -1.0, 0.03)
	pm.spread = 1.5
	pm.initial_velocity_min = 20.0
	pm.initial_velocity_max = 25.0
	pm.gravity = Vector3.ZERO
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = 1300
	_rain.lifetime = 0.75
	_rain.preprocess = 0.75
	_rain.local_coords = false
	_rain.process_material = pm
	_rain.draw_pass_1 = drop
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	add_child(_rain)
	var p := AudioStreamPlayer.new()
	p.name = "RainSound"
	p.stream = _rain_loop()
	p.bus = &"Surface"
	p.volume_db = -9.0
	p.autoplay = true
	add_child(p)


func _process(_delta: float) -> void:
	if _rain == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		var f := -cam.global_basis.z
		_rain.global_position = cam.global_position + Vector3(f.x, 0.0, f.z) * 14.0 + Vector3.UP * 9.0


## 3 s Regenrauschen mit einzelnen Tropfen, nahtlos.
static func _rain_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var n := 66150
	var fade := 4410
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var hp := 0.0
	var drop := 0.0
	var ph := 0.0
	var freq := 0.0
	for i in n + fade:
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.42
		hp += (lp - hp) * 0.06
		if rng.randf() < 0.0012:
			drop = rng.randf_range(0.2, 0.7)
			freq = rng.randf_range(900.0, 2400.0) / 22050.0
		drop *= 0.985
		ph += freq
		raw[i] = (lp - hp) * 0.5 + sin(ph * TAU) * drop * 0.18
	for i in fade:
		raw[i] = lerpf(raw[n + i], raw[i], float(i) / fade)
	return to_wav(raw.slice(0, n), true)


static func to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = samples.size()
	return s
