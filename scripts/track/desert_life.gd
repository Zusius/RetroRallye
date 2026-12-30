extends "res://scripts/track/north_life.gd"
## Was sich in der Wüste bewegt: Staubteufel, Lagerfeuer, Luftspiegelungen, dazu Sterne und Mond.
## Geier (add_gulls mit dunklen Vögeln) und Rauch (add_steam) kommen von Küste und Norden.

var _devils: Array = []              ## [Knoten, Mitte, Radius, Tempo, Phase]
var _fires: Array = []               ## [Knoten, Licht, Phase]
var _mirage: MeshInstance3D
var _stars: Node3D
var _star_mat: StandardMaterial3D
var _seen := -1.0


## Lagerfeuer: Flammen, die flackern, und Licht auf dem Sand
func add_fire(at: Vector3, power := 5.0) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	for k in 3:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.34
		c.top_radius = 0.0
		c.height = 1.2 + k * 0.25
		c.radial_segments = 5
		c.rings = 0
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = [Color(1, 0.50, 0.10), Color(1, 0.76, 0.20), Color(1, 0.35, 0.08)][k]
		c.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(sin(k * 2.1) * 0.22, 0.55 + k * 0.1, cos(k * 2.1) * 0.22)
		root.add_child(mi)
	var o: OmniLight3D = null
	if power > 0.0:
		o = OmniLight3D.new()
		o.position.y = 1.5
		o.light_color = Color(1, 0.55, 0.22)
		o.light_energy = power
		o.omni_range = 17.0
		o.distance_fade_enabled = true
		o.distance_fade_begin = 110.0
		o.distance_fade_length = 40.0
		root.add_child(o)
	_fires.append([root, o, at.x + at.z, power])


## Staubteufel: ein hoher Wirbel aus Sand, der langsam seine Kreise zieht
func add_devil(at: Vector3, reach: float) -> void:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	for k in 7:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.5 + k * k * 0.07
		c.top_radius = 0.6 + (k + 1) * (k + 1) * 0.07
		c.height = 2.4
		c.radial_segments = 8
		c.rings = 0
		c.cap_top = false
		c.cap_bottom = false
		var m := StandardMaterial3D.new()
		m.albedo_texture = track._tex_noise(16, Color(0.88, 0.66, 0.40), 0.10, 340)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1, 1, 1, 0.62 - k * 0.07)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		c.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		mi.position.y = 1.0 + k * 2.2
		root.add_child(mi)
	_devils.append([root, at, reach, 0.10 + fposmod(at.x, 1.0) * 0.08, at.z])


## Flimmernder blauer Streifen am Horizont, nur über dem Salz zu sehen
func add_mirage() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 72:
		var a := TAU * k / 72.0
		var b := TAU * (k + 1) / 72.0
		var h := 0.7 + 1.5 * absf(sin(k * 1.9))
		var p := Vector3(cos(a), 0, sin(a)) * 330.0
		var q := Vector3(cos(b), 0, sin(b)) * 330.0
		for v: Vector3 in [p, q, q + Vector3.UP * h, p, q + Vector3.UP * h, p + Vector3.UP * h]:
			st.add_vertex(v)
	_mirage = MeshInstance3D.new()
	_mirage.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.66, 0.80, 0.93, 0.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	_mirage.mesh.surface_set_material(0, m)
	_mirage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mirage.visible = false
	add_child(_mirage)


## Sterne mit Milchstraße und Mond. Im Finale verblassen sie, bevor die Sonne aufgeht.
func add_stars(moon: Vector3) -> void:
	_stars = Node3D.new()
	add_child(_stars)
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.disable_fog = true
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.albedo_color = Color(0.95, 0.96, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 7.0
	box.material = _star_mat
	mm.mesh = box
	mm.instance_count = 900
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var ax := Vector3(0.3, 0.5, 0.8).normalized()
	for k in 900:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.10, 1.4)
		var v := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e))
		if k % 2:   # die Hälfte liegt im Band der Milchstraße
			v = (v - ax * v.dot(ax) * rng.randf_range(0.75, 1.05)).normalized()
			v.y = maxf(absf(v.y), 0.08)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.35, 1.4)), v * 3000.0))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.extra_cull_margin = 16000.0
	_stars.add_child(stars)
	var ball := SphereMesh.new()
	ball.radius = 120.0
	ball.height = 240.0
	ball.radial_segments = 12
	ball.rings = 8
	var mm2 := _star_mat.duplicate() as StandardMaterial3D
	mm2.albedo_color = Color(0.98, 0.95, 0.84)
	ball.material = mm2
	var mi := MeshInstance3D.new()
	mi.name = "Moon"
	mi.mesh = ball
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = moon.normalized() * 2700.0
	_stars.add_child(mi)


func _process(delta: float) -> void:
	super(delta)
	for f: Array in _fires:
		var n: Node3D = f[0]
		var on: float = 1.0 + 0.16 * sin(_t * 11.0 + f[2]) + 0.10 * sin(_t * 23.0 + f[2] * 2.0)
		n.scale = Vector3(1.0, on, 1.0)
		if f[1]:
			(f[1] as OmniLight3D).light_energy = float(f[3]) * (0.8 + 0.2 * on)
	for d: Array in _devils:
		var a: float = _t * d[3] + d[4]
		var root: Node3D = d[0]
		root.position = d[1] + Vector3(cos(a) * d[2], 0, sin(a * 1.3) * d[2])
		for k in root.get_child_count():
			var c := root.get_child(k) as Node3D
			c.rotation.y = -_t * (7.0 - k * 0.5)
			c.position.x = sin(_t * 1.7 + k * 0.5) * k * 0.14
			c.position.z = cos(_t * 1.4 + k * 0.6) * k * 0.14
	if _stars == null and _mirage == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _stars:
		_stars.global_position = cam.global_position
		if track.condition == "nachtsturm":
			_fade_stars(track.nearest(cam.global_position.x, cam.global_position.z).along / track.finish_dist)
	if _mirage:
		var q := track.nearest(cam.global_position.x, cam.global_position.z)
		var on: float = track._land.coast.get_v("pale", q.along)
		_mirage.visible = on > 0.3
		_mirage.global_position = Vector3(cam.global_position.x, float(q.height) + 0.4, cam.global_position.z)
		(_mirage.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 0.75 * on
		_mirage.rotation.y = sin(_t * 0.31) * 0.02
		_mirage.scale.y = 0.8 + 0.35 * sin(_t * 2.3)


func _fade_stars(at: float) -> void:
	if absf(at - _seen) < 0.003:
		return
	_seen = at
	var a := 1.0 - smoothstep(0.46, 0.62, at)
	_stars.visible = a > 0.01
	_star_mat.albedo_color.a = a
	((_stars.get_node("Moon") as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = a
