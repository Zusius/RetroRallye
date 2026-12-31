extends Node3D
## Drift-Modus: Reifenqualm hinter den Hinterrädern und schwarze Spuren auf dem Asphalt. Reine Optik, Kind des Autos.

const Stages := preload("res://scripts/track/stages.gd")
const MARKS := 900                   ## so viele Stücke Spur liegen höchstens, dann verschwinden die ältesten
const STEP := 0.55                   ## Länge eines Stücks (m)
const FROM := 10.0                   ## ab diesem Winkel qualmt es (Grad) ...
const FULL := 26.0                   ## ... ab hier richtig

var _car: Node3D
var _smoke: Array[CPUParticles3D] = []
var _marks: MultiMesh
var _next := 0
var _last := [Vector3.INF, Vector3.INF]
var _amount := 0.0


func _ready() -> void:
	_car = get_parent() as Node3D
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in 2:
		_smoke.append(_puffs())
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.06)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	m.render_priority = 2
	quad.material = m
	_marks.mesh = quad
	_marks.instance_count = MARKS
	_marks.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _marks
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -3000.0, Vector3.ONE * 6000.0)   # die Stücke liegen über die ganze Strecke verteilt
	add_child(mi)
	var timer := get_tree().get_first_node_in_group("stage_timer")
	if timer:
		timer.connect("run_reset", clear)


func _puffs() -> CPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	if Stages.condition == "hafennacht":   # im Flutlicht, sonst leuchtet er wie Schnee
		m.albedo_color = Color(0.50, 0.50, 0.56)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # vor der Linse keine Wand aus Qualm
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 6.0
	m.render_priority = 3                # über den Spuren am Boden
	quad.material = m
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = 46
	p.lifetime = 1.25
	p.lifetime_randomness = 0.35
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.spread = 38.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.2
	p.damping_min = 0.8
	p.damping_max = 1.6
	p.gravity = Vector3(0.25, 0.9, 0)
	p.particle_flag_rotate_y = false
	p.angle_min = 0.0
	p.angle_max = 90.0
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0.0, 0.28))
	grow.add_point(Vector2(0.35, 0.95))
	grow.add_point(Vector2(1.0, 1.75))
	p.scale_amount_curve = grow
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.05
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.44), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.0)])
	p.color_ramp = fade
	var tone := Gradient.new()
	tone.colors = PackedColorArray([Color(0.80, 0.74, 0.80), Color(0.98, 0.93, 0.96)])
	p.color_initial_ramp = tone
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func clear() -> void:
	_next = 0
	_marks.visible_instance_count = 0
	_last = [Vector3.INF, Vector3.INF]


func _physics_process(_delta: float) -> void:
	var a := absf(_car.slip_angle_deg)
	var on: bool = _car.speed_kmh > 14.0 and a < 160.0
	_amount = smoothstep(FROM, FULL, a) if on else 0.0
	for i in 2:
		var w: Object = _car._wheels[2 + i]
		var hot: float = maxf(_amount, 0.8 if w.spinning and _car.speed_kmh > 4.0 else 0.0) if w.grounded and w.on_road else 0.0
		_smoke[i].global_position = w.contact + Vector3.UP * 0.18
		_smoke[i].direction = (Vector3.UP * 0.6 + _car.linear_velocity * 0.12).normalized()
		_smoke[i].initial_velocity_max = 2.2 + _car.linear_velocity.length() * 0.10
		_smoke[i].emitting = hot > 0.15
		_smoke[i].speed_scale = 1.0
		if hot < 0.2:
			_last[i] = Vector3.INF
			continue
		var at: Vector3 = w.contact + w.normal * 0.035
		if not _last[i].is_finite() or _last[i].distance_to(at) > 3.0:
			_last[i] = at
			continue
		var way: Vector3 = at - _last[i]
		if way.length() < STEP:
			continue
		var x: Vector3 = way.normalized().cross(w.normal).normalized()
		_marks.set_instance_transform(_next % MARKS, Transform3D(Basis(x * 0.24, w.normal, -way * 1.06), (at + _last[i]) * 0.5))
		_marks.set_instance_color(_next % MARKS, Color(1, 1, 1, 0.28 + 0.34 * hot))
		_next += 1
		_marks.visible_instance_count = mini(_next, MARKS)
		_last[i] = at
