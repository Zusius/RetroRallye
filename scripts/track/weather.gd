extends Node3D
## Himmel, Licht, Regen, Nebel und Schneesturm je Zustand der Etappe. Wird vom TrackBuilder angehängt;
## Winter lässt die Grundeinstellung aus main.tscn unverändert.

const SynthUtil := preload("res://scripts/audio/synth_util.gd")
const Stages := preload("res://scripts/track/stages.gd")
const LOOK := {
	"hitze": {"top": Color(0.22, 0.46, 0.80), "horizon": Color(0.95, 0.85, 0.68), "fog": Color(0.94, 0.82, 0.64),
		"density": 0.62, "far": 2200.0, "sun": Color(1.0, 0.92, 0.74), "energy": 1.35, "ambient": 0.95},
	"abendrot": {"top": Color(0.24, 0.20, 0.44), "horizon": Color(1.0, 0.54, 0.30), "fog": Color(0.86, 0.50, 0.38),
		"density": 0.70, "far": 1700.0, "sun": Color(1.0, 0.72, 0.50), "energy": 0.95, "ambient": 0.85},
	"sternnacht": {"top": Color(0.02, 0.03, 0.10), "horizon": Color(0.20, 0.13, 0.22), "fog": Color(0.14, 0.10, 0.18),
		"density": 0.80, "far": 1300.0, "sun": Color(0.62, 0.70, 1.0), "energy": 0.38, "ambient": 1.2},
	"sandsturm": {"top": Color(0.62, 0.40, 0.20), "horizon": Color(0.78, 0.54, 0.29), "fog": Color(0.78, 0.54, 0.29),
		"density": 1.0, "near": 8.0, "far": 118.0, "sun": Color(1.0, 0.80, 0.55), "energy": 0.35, "ambient": 0.95},
	"morgen": {"top": Color(0.20, 0.24, 0.46), "horizon": Color(1.0, 0.58, 0.28), "fog": Color(0.80, 0.50, 0.36),
		"density": 0.80, "far": 900.0, "sun": Color(1.0, 0.60, 0.34), "energy": 0.75, "ambient": 0.95},
	"sommer": {"top": Color(0.24, 0.47, 0.80), "horizon": Color(0.74, 0.84, 0.92), "fog": Color(0.70, 0.80, 0.89),
		"density": 0.50, "far": 2800.0, "sun": Color(1.0, 0.93, 0.80), "energy": 1.25, "ambient": 1.0},
	"regen": {"top": Color(0.22, 0.25, 0.30), "horizon": Color(0.40, 0.44, 0.48), "fog": Color(0.38, 0.42, 0.46),
		"density": 0.88, "far": 1300.0, "sun": Color(0.80, 0.86, 0.95), "energy": 0.40, "ambient": 1.05},
	"nebel": {"top": Color(0.25, 0.28, 0.31), "horizon": Color(0.25, 0.28, 0.31), "fog": Color(0.25, 0.28, 0.31),
		"density": 1.0, "near": 4.0, "far": 58.0, "sun": Color(0.90, 0.93, 0.95), "energy": 0.10, "ambient": 0.9},
	"wind": {"top": Color(0.33, 0.43, 0.55), "horizon": Color(0.66, 0.72, 0.76), "fog": Color(0.60, 0.67, 0.72),
		"density": 0.62, "far": 2200.0, "sun": Color(0.96, 0.95, 0.92), "energy": 0.85, "ambient": 1.0},
	"nacht": {"top": Color(0.05, 0.07, 0.13), "horizon": Color(0.13, 0.16, 0.22), "fog": Color(0.11, 0.14, 0.20),
		"density": 0.92, "far": 900.0, "sun": Color(0.55, 0.65, 0.90), "energy": 0.16, "ambient": 0.75},
	"klar": {"top": Color(0.20, 0.45, 0.82), "horizon": Color(0.78, 0.87, 0.95), "fog": Color(0.74, 0.84, 0.93),
		"density": 0.55, "far": 2600.0, "sun": Color(1.0, 0.94, 0.84), "energy": 1.05, "ambient": 0.9},
	"abend": {"top": Color(0.20, 0.25, 0.50), "horizon": Color(0.95, 0.60, 0.50), "fog": Color(0.60, 0.50, 0.62),
		"density": 0.70, "far": 1500.0, "sun": Color(1.0, 0.66, 0.46), "energy": 0.75, "ambient": 0.85},
	"polar": {"top": Color(0.015, 0.03, 0.09), "horizon": Color(0.05, 0.12, 0.20), "fog": Color(0.05, 0.10, 0.17),
		"density": 0.75, "far": 1500.0, "sun": Color(0.50, 0.68, 1.0), "energy": 0.42, "ambient": 1.5},
	"wehen": {"top": Color(0.50, 0.56, 0.64), "horizon": Color(0.66, 0.71, 0.78), "fog": Color(0.66, 0.71, 0.78),
		"density": 1.0, "near": 18.0, "far": 190.0, "sun": Color(0.86, 0.90, 1.0), "energy": 0.35, "ambient": 0.95},
	"kirschabend": {"top": Color(0.36, 0.32, 0.62), "horizon": Color(1.0, 0.66, 0.52), "fog": Color(0.90, 0.62, 0.56),
		"density": 0.62, "far": 2100.0, "sun": Color(1.0, 0.76, 0.54), "energy": 1.15, "ambient": 0.95, "angle": Vector3(-28, -62, 0)},
	"hafennacht": {"top": Color(0.03, 0.045, 0.12), "horizon": Color(0.19, 0.15, 0.30), "fog": Color(0.12, 0.11, 0.21),
		"density": 0.70, "far": 1500.0, "sun": Color(0.56, 0.66, 1.0), "energy": 0.36, "ambient": 1.15, "angle": Vector3(-42, 118, 0)},
	"moor": {"top": Color(0.40, 0.45, 0.43), "horizon": Color(0.40, 0.45, 0.43), "fog": Color(0.40, 0.45, 0.43),
		"density": 1.0, "near": 6.0, "far": 76.0, "sun": Color(0.90, 0.95, 0.90), "energy": 0.22, "ambient": 1.1},
	"sturm": {"top": Color(0.24, 0.28, 0.36), "horizon": Color(0.24, 0.28, 0.36), "fog": Color(0.24, 0.28, 0.36),
		"density": 1.0, "near": 3.0, "far": 66.0, "sun": Color(0.86, 0.90, 1.0), "energy": 0.10, "ambient": 0.8},
}

var condition := "winter"
var moor := false                  ## Nebel an der Küste: heller, grünlich, etwas mehr Sicht
## Finale der Wüste: [Anteil der Strecke, Himmel], dazwischen geht eins ins andere über
const DAWN := [[0.0, "sternnacht"], [0.46, "sternnacht"], [0.62, "morgen"], [0.70, "morgen"], [0.84, "sandsturm"], [1.0, "sandsturm"]]
const DAWN_STORM := Vector2(0.64, 0.82)   ## in diesem Stück legt der Sturm los
const WIND := 4.2                  ## stärkste Böe: seitliche Beschleunigung (m/s²)
const RAIN_DB := -9.0

var track: Node3D
var gusts: Array[Dictionary] = []  ## {from, to, dir, power}: Böen an festen Stellen, für alle gleich
var _rain: GPUParticles3D
var _flakes: ParticleProcessMaterial
var _wind_sound: AudioStreamPlayer
var _gust := Vector3.ZERO          ## aktuelle Böe am Auto (Welt), Länge 0..1
var _car: RigidBody3D
var _env: Environment              ## nur beim Wechsel unterwegs (DAWN)
var _sun: DirectionalLight3D
var _fog := Vector2.ZERO           ## Nebelanfang und Anteil am Himmel ohne dichten Nebel
var _shown := -1.0
var _line: Array = DAWN            ## Himmel über die Strecke verteilt
var _onset := DAWN_STORM           ## Anteil der Strecke, auf dem Regen oder Sturm loslegt
var _flash := 0.0                  ## Blitz: 1 -> 0
var _next_flash := 6.0             ## s
var _thunder: AudioStreamPlayer
var _lit := false                  ## Scheinwerfer beim Umschlagen eingeschaltet
var _storm := 1.0                  ## 0..1 wie stark der Sturm gerade ist


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if LOOK.has(condition):
		_apply_look.call_deferred(LOOK["moor" if moor and condition == "nebel" else condition])
	if condition in ["regen", "nacht"]:
		_build_rain()
	elif condition == "wind":
		_build_gusts()
		_build_wind_sound()
	elif condition in ["sturm", "wehen", "sandsturm"]:
		_build_storm()
	elif condition == "kirschabend":
		_build_petals()
	elif Stages.CHANGE.has(condition):
		_build_change()
	elif condition == "nachtsturm":
		_storm = 0.0
		_apply_look.call_deferred(LOOK["sternnacht"])
		_build_storm()
		gusts = gusts.filter(func(e: Dictionary) -> bool: return float(e.from) > DAWN_STORM.x * track.finish_dist)


## Wetterwechsel unterwegs, siehe Stages.CHANGE
func _build_change() -> void:
	var c: Dictionary = Stages.CHANGE[condition]
	_storm = 0.0
	_onset = Vector2(track.change_from, track.change_to) / float(track.finish_dist)
	_line = [[0.0, c.from], [maxf(_onset.x - 0.04, 0.01), c.from], [_onset.y, c.to], [1.0, c.to]]
	_apply_look.call_deferred(LOOK[c.from])
	if condition == "gewitter":
		_build_rain()
		_thunder = AudioStreamPlayer.new()
		_thunder.stream = _thunder_sound()
		_thunder.bus = &"Surface"
		_thunder.volume_db = 1.5
		add_child(_thunder)
	else:
		_build_storm()
		gusts = gusts.filter(func(e: Dictionary) -> bool: return float(e.from) > track.change_to)
	_rain.emitting = false


## Boden, Grip und Licht zum Wechsel; Blitze, sobald es schüttet
func _change(delta: float) -> void:
	var t: float = track.change_at(track.project_distance(_car.global_position))
	track.show_change(t)
	if (t > 0.35) != _lit:
		_lit = t > 0.35
		_car.set_lights(_lit, 1.9 if condition == "gewitter" else 1.0)
	var sound := get_node_or_null("RainSound") as AudioStreamPlayer
	if sound:
		sound.volume_db = lerpf(-55.0, RAIN_DB, sqrt(t))
	if condition != "gewitter":
		return
	_flash = maxf(_flash - delta * 3.2, 0.0)
	_next_flash -= delta * float(t > 0.5)
	if _next_flash <= 0.0:
		_next_flash = randf_range(9.0, 19.0)
		_flash = 1.0
		_thunder.pitch_scale = randf_range(0.85, 1.1)
		get_tree().create_timer(randf_range(0.5, 1.6), false).timeout.connect(_thunder.play)
	if _env and _sun:
		var now: Dictionary = LOOK.regen
		if t > 0.99:
			_env.ambient_light_energy = float(now.ambient) + 1.1 * _flash
			_sun.light_energy = float(now.energy) + 0.9 * _flash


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
			_fog = Vector2(env.fog_depth_begin, env.fog_sky_affect)
			if look.has("near"):   # dicht: auch der Himmel verschwindet
				env.fog_depth_begin = look.near
				env.fog_sky_affect = 1.0
			env.ambient_light_energy = look.ambient
			n.environment = env
			_env = env
		elif n is DirectionalLight3D:
			n.light_color = look.sun
			n.light_energy = look.energy
			if look.has("angle"):
				n.rotation_degrees = look.angle
			_sun = n


## Der Himmel hängt daran, wie weit man ist, nicht an der Zeit
func _dawn() -> void:
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as RigidBody3D
	if _env == null or _sun == null or _car == null:
		return
	var at: float = track.project_distance(_car.global_position) / float(track.finish_dist)
	_storm = smoothstep(_onset.x, _onset.y, at)
	_rain.amount_ratio = _storm
	_rain.emitting = _storm > 0.01
	if absf(at - _shown) < 0.002:
		return
	_shown = at
	var k := 0
	while k < _line.size() - 2 and at > float(_line[k + 1][0]):
		k += 1
	var a: Dictionary = LOOK[_line[k][1]]
	var b: Dictionary = LOOK[_line[k + 1][1]]
	var t := smoothstep(float(_line[k][0]), float(_line[k + 1][0]), at)
	var sky := _env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = (a.top as Color).lerp(b.top, t)
	sky.sky_horizon_color = (a.horizon as Color).lerp(b.horizon, t)
	sky.ground_horizon_color = sky.sky_horizon_color
	_env.fog_light_color = (a.fog as Color).lerp(b.fog, t)
	_env.fog_density = lerpf(a.density, b.density, t)
	_env.fog_depth_end = 1.0 / lerpf(1.0 / float(a.far), 1.0 / float(b.far), t)
	_env.fog_depth_begin = lerpf(a.get("near", _fog.x), b.get("near", _fog.x), t)
	_env.fog_sky_affect = lerpf(1.0 if a.has("near") else _fog.y, 1.0 if b.has("near") else _fog.y, t)
	_env.ambient_light_energy = lerpf(a.ambient, b.ambient, t)
	_sun.light_color = (a.sun as Color).lerp(b.sun, t)
	_sun.light_energy = lerpf(a.energy, b.energy, t)


func _build_rain() -> void:
	var drop := BoxMesh.new()
	drop.size = Vector3(0.022, 0.75, 0.022)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.70, 0.77, 0.85, 0.34)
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
	p.volume_db = RAIN_DB
	p.autoplay = true
	add_child(p)


func _process(delta: float) -> void:
	if condition == "nachtsturm" or Stages.CHANGE.has(condition):
		_dawn()
		if _car and condition != "nachtsturm":
			_change(delta)
	if _wind_sound:
		_wind_sound.volume_db = lerpf(lerpf(-34.0, -15.0, _storm), -2.0, _gust.length())
		_wind_sound.pitch_scale = 0.9 + 0.35 * _gust.length()
	if _rain == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam:
		if track.def.has("alps"):   # im Tunnel bleibt es trocken
			var dry: bool = track.roofed(track.nearest(cam.global_position.x, cam.global_position.z).along)
			_rain.emitting = not dry
			var sound := get_node_or_null("RainSound") as AudioStreamPlayer
			if sound:
				sound.volume_db = move_toward(sound.volume_db, RAIN_DB - (16.0 if dry else 0.0), 45.0 * delta)
		var f := -cam.global_basis.z
		var up := 4.0 if _flakes or condition == "kirschabend" else 9.0
		_rain.global_position = cam.global_position + Vector3(f.x, 0.0, f.z) * 14.0 + Vector3.UP * up
	if _flakes:
		var blow := Vector3(0.9, -0.45, 0.35) + _gust * 3.0
		_flakes.direction = blow.normalized()
		_flakes.initial_velocity_min = 10.0 + 9.0 * _gust.length()
		_flakes.initial_velocity_max = 16.0 + 12.0 * _gust.length()


## Kirschblüten: einzelne Blütenblätter segeln durch die Luft
func _build_petals() -> void:
	var leaf := QuadMesh.new()
	leaf.size = Vector2(0.17, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.0
	m.distance_fade_max_distance = 3.0
	leaf.material = m
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24.0, 7.0, 30.0)
	pm.direction = Vector3(0.8, -0.5, 0.3)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0.05, -0.12, 0.0)
	pm.angle_max = 360.0
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var tones := Gradient.new()
	tones.colors = PackedColorArray([Color(1.0, 0.58, 0.74), Color(1.0, 0.80, 0.88)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = tones
	pm.color_initial_ramp = ramp
	_rain = GPUParticles3D.new()
	_rain.name = "Petals"
	_rain.amount = 420
	_rain.lifetime = 7.0
	_rain.preprocess = 7.0
	_rain.local_coords = false
	_rain.process_material = pm
	_rain.draw_pass_1 = leaf
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	add_child(_rain)


## Böen drücken das Auto zur Seite, abhängig nur vom Ort auf der Strecke.
func _physics_process(delta: float) -> void:
	if Stages.CHANGE.has(condition) and is_instance_valid(_car):
		_car.turn = track.change_at(track.project_distance(_car.global_position))
		_car.turn_to = Stages.CHANGE[condition].ground
	if gusts.is_empty():
		return
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as RigidBody3D
		if _car == null:
			return
	var d: float = track.project_distance(_car.global_position)
	var g := Vector3.ZERO
	for e in gusts:
		if d > e.from and d < e.to and not track.roofed(d):
			g = e.dir * float(e.power) * smoothstep(e.from, e.from + 18.0, d) * (1.0 - smoothstep(e.to - 18.0, e.to, d))
	_gust = _gust.lerp(g, 1.0 - exp(-8.0 * delta))
	var speed := _car.linear_velocity.length()
	_car.apply_central_force(g * WIND * _car.mass * smoothstep(4.0, 16.0, speed))


## Seitenböen an festen Stellen, oben am Berg stärker
func _build_gusts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(track.def.seed) + 606
	var d := 130.0
	while d < track.finish_dist - 80.0:
		var length := rng.randf_range(55.0, 95.0)
		var i: int = track._index_at(d + length * 0.5)
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var right: Vector3 = track._right_at(i)
		gusts.append({"from": d, "to": d + length, "dir": Vector3(right.x, 0.0, right.z).normalized() * side,
			"power": rng.randf_range(0.55, 0.8) + 0.2 * smoothstep(20.0, 80.0, track.points[i].y)})
		d += length + rng.randf_range(70.0, 160.0)


func _build_wind_sound() -> void:
	_wind_sound = AudioStreamPlayer.new()
	_wind_sound.name = "WindSound"
	_wind_sound.stream = _wind_loop()
	_wind_sound.bus = &"Surface"
	_wind_sound.volume_db = -15.0
	_wind_sound.autoplay = true
	add_child(_wind_sound)


func _build_storm() -> void:
	_build_gusts()
	var flake := BoxMesh.new()          # kurze Striche in Flugrichtung
	flake.size = Vector3(0.05, 0.30, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.92, 0.72, 0.44, 0.75) if condition in ["sandsturm", "nachtsturm"] else Color(0.66, 0.71, 0.80, 0.85)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 3.5
	flake.material = m
	_flakes = ParticleProcessMaterial.new()
	_flakes.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_flakes.emission_box_extents = Vector3(22.0, 6.0, 24.0)
	_flakes.spread = 9.0
	_flakes.particle_flag_align_y = true
	_flakes.gravity = Vector3.ZERO
	_rain = GPUParticles3D.new()
	_rain.name = "Snowfall"
	_rain.amount = 5200
	_rain.lifetime = 1.1
	_rain.preprocess = 1.1
	_rain.local_coords = false
	_rain.process_material = _flakes
	_rain.draw_pass_1 = flake
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	add_child(_rain)
	_build_wind_sound()


## 4 s Windheulen: tiefes Rauschen plus ein wandernder, weicher Pfeifton. Nahtlos.
static func _wind_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := 88200
	var fade := 8820
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var lp2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var c := Vector3.ZERO
	for i in n + fade:
		var t := i / 22050.0
		if i % 256 == 0:
			c = SynthUtil.bp(430.0 + 150.0 * sin(TAU * t / 4.0) + 60.0 * sin(TAU * t * 0.75), 7.0)
		var w := rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.09
		lp2 += (lp - lp2) * 0.09
		var y := c.x * w + z1
		z1 = z2 - c.y * y
		z2 = -c.x * w - c.z * y
		raw[i] = lp2 * 2.6 + y * 0.9
	for i in fade:
		raw[i] = lerpf(raw[n + i], raw[i], float(i) / fade)
	return to_wav(raw.slice(0, n), true)


## Donner: tiefes Grollen, das in ein paar Stößen ausläuft
static func _thunder_sound() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var n := 77000
	var raw := PackedFloat32Array()
	raw.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := i / 22050.0
		lp += (rng.randf_range(-1.0, 1.0) - lp) * (0.10 * exp(-t * 1.3) + 0.012)
		lp2 += (lp - lp2) * 0.14
		var swell := exp(-t * 1.5) + 0.55 * exp(-pow((t - 0.75) * 3.2, 2.0)) + 0.4 * exp(-pow((t - 1.6) * 2.4, 2.0))
		raw[i] = lp2 * swell * 2.4 * minf(t * 60.0, 1.0) * minf((3.49 - t) * 3.0, 1.0)
	return to_wav(raw, false)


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
