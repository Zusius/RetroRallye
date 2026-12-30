extends "res://scripts/track/coast_life.gd"
## Was sich im Gebirge bewegt: Seilbahn, Wasserfälle und Dohlen (add_gulls mit dunklen Vögeln).
## Dazu der Hall im Tunnel: ein Effekt auf dem Bus SFX, der sonst ganz aus ist.

const CABIN_SPEED := 5.0             ## m/s

const HALL := 0.30                   ## Anteil des Halls mitten im Tunnel
const HALL_TIME := 0.35              ## s zum Ein- und Ausblenden

var _hall: AudioEffectReverb
var _hall_wet := 0.0
var _car: Node3D
var _cabins: Array = []              ## [Knoten, Punkte, Länge, Versatz]
var _fall_mat: StandardMaterial3D


func _process(delta: float) -> void:
	super(delta)
	_echo(delta)
	if _fall_mat:
		_fall_mat.uv1_offset.y = -fposmod(_t * 0.9, 1.0)
	for c: Array in _cabins:
		# hin und zurück, an den Enden kurz stehen
		var way: float = c[2]
		var s := pingpong(_t * CABIN_SPEED + c[3], way + 30.0) - 15.0
		var n: Node3D = c[0]
		n.position = _along(c[1], clampf(s, 0.0, way))
		n.rotation.z = sin(_t * 1.1 + c[3]) * 0.03


func _echo(delta: float) -> void:
	if not is_instance_valid(_car):
		_car = get_tree().get_first_node_in_group("player_car") as Node3D
	var inside: bool = _car != null and track.roofed(track.nearest(_car.global_position.x, _car.global_position.z).along)
	_hall_wet = move_toward(_hall_wet, HALL if inside else 0.0, HALL / HALL_TIME * delta)
	var bus := AudioServer.get_bus_index(&"SFX")
	if bus < 0 or _hall == null and _hall_wet <= 0.0:
		return
	if _hall == null:
		_hall = AudioEffectReverb.new()
		_hall.room_size = 0.62
		_hall.damping = 0.35
		_hall.spread = 0.8
		_hall.hipass = 0.12
		_hall.predelay_msec = 45.0
		_hall.predelay_feedback = 0.25
		_hall.dry = 1.0
		_hall.wet = 0.0
		AudioServer.add_bus_effect(bus, _hall)
	_hall.wet = _hall_wet
	if _hall_wet <= 0.0:
		_stop_echo()


func _stop_echo() -> void:
	var bus := AudioServer.get_bus_index(&"SFX")
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1) if bus >= 0 else []:
		if AudioServer.get_bus_effect(bus, i) == _hall:
			AudioServer.remove_bus_effect(bus, i)
	_hall = null


func _exit_tree() -> void:
	if _hall:
		_stop_echo()


static func _along(pts: PackedVector3Array, s: float) -> Vector3:
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if s <= l or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(s / l, 0.0, 1.0))
		s -= l
	return pts[-1]


## Gondel am Seil; pts = Verlauf des Seils
func add_cabin(pts: PackedVector3Array, offset: float, c: Color) -> void:
	var way := 0.0
	for i in pts.size() - 1:
		way += pts[i].distance_to(pts[i + 1])
	var root := Node3D.new()
	add_child(root)
	var dir := pts[-1] - pts[0]
	root.rotation.y = atan2(-dir.x, -dir.z)
	for q: Array in [[Vector3(0, -3.6, 0), Vector3(2.0, 2.0, 3.2), c], [Vector3(0, -3.2, 0), Vector3(2.06, 0.8, 2.8), Color(0.16, 0.22, 0.30)],
			[Vector3(0, -2.5, 0), Vector3(2.2, 0.2, 3.4), Color(0.9, 0.9, 0.88)], [Vector3(0, -1.2, 0), Vector3(0.16, 2.6, 0.16), Color(0.2, 0.2, 0.22)],
			[Vector3(0, 0.1, 0), Vector3(0.3, 0.3, 1.4), Color(0.2, 0.2, 0.22)]]:
		var box := BoxMesh.new()
		box.size = q[1]
		box.material = track._mat(track._tex_noise(8, q[2], 0.03, 317))
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.position = q[0]
		root.add_child(mi)
	_cabins.append([root, pts, way, offset])


## Wasserfall als Fläche: a, b = oben links und rechts, c, d = unten rechts und links
func add_fall(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if _fall_mat == null:
		var img := Image.create(16, 64, false, Image.FORMAT_RGBA8)
		var r := RandomNumberGenerator.new()
		r.seed = 77
		for x in 16:
			var streak := r.randf()
			for y in 64:
				var v := streak * 0.6 + 0.4 * absf(sin((y + streak * 64.0) * TAU / 64.0 * (1 + x % 3)))
				img.set_pixel(x, y, Color(0.62, 0.80, 0.86).lerp(Color(0.97, 0.99, 1.0), v))
		_fall_mat = track._mat(track._img_tex(img)).duplicate()
		_fall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := a.distance_to(d) / 9.0
	for v: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [c, Vector2(1, tall)], [a, Vector2(0, 0)], [c, Vector2(1, tall)], [d, Vector2(0, tall)]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, _fall_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Gischt am Fuß
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.26
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.96, 0.98)
	box.material = m
	var p := CPUParticles3D.new()
	p.mesh = box
	p.amount = 26
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.2, 0.1, 1.2)
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -7.0, 0)
	p.scale_amount_min = 0.3
	p.scale_amount_max = 1.0
	p.visibility_range_end = 120.0
	p.position = (c + d) * 0.5 + Vector3.UP * 0.2
	add_child(p)
