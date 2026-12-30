extends "res://scripts/track/alps_life.gd"
## Was sich im Norden bewegt: Polarlicht, Dampf der heißen Quellen, Rauch aus Schornsteinen und dem Vulkan.
## Hall in den Eishöhlen und Vögel kommen aus dem Gebirge und von der Küste.

var _aurora: ShaderMaterial
var _puff: Mesh
var _sky: Node3D


## Dampf oder Rauch; size = Größe unten (m), high = wie hoch er steigt
func add_steam(at: Vector3, c: Color, size: float, high: float, n := 9, drift := Vector3(0.35, 1.0, 0.1), reach := 260.0) -> void:
	if _puff == null:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.7
		s.radial_segments = 7
		s.rings = 4
		_puff = s
	var m := StandardMaterial3D.new()
	m.albedo_texture = track._tex_noise(8, Color(0.94, 0.94, 0.94), 0.03, 319)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var p := CPUParticles3D.new()
	p.mesh = _puff
	p.material_override = m
	p.amount = n
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.direction = drift.normalized()
	p.spread = 9.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = high / 7.0 * 0.85
	p.initial_velocity_max = high / 7.0 * 1.15
	p.scale_amount_min = size * 0.8
	p.scale_amount_max = size * 1.2
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0.0, 0.7))
	grow.add_point(Vector2(1.0, 3.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(c.r, c.g, c.b, 0.75))
	fade.set_color(1, Color(c.r, c.g, c.b, 0.0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if reach > 0.0:
		p.visibility_range_end = reach
	p.position = at
	add_child(p)


## Vorhänge aus Licht am Nachthimmel, dazu Sterne. Beides wandert mit der Kamera, liegt also unendlich weit weg.
func add_aurora() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[0.0, 0.0, 420.0, 190.0, 0.0], [2.2, 2.0, 520.0, 240.0, 0.35], [4.3, 4.0, 470.0, 170.0, 0.7]]:
		var prev := Vector3.ZERO
		for k in 121:
			var t := (k / 120.0 - 0.5) * 3.4
			var r: float = b[2] + 70.0 * sin(t * 5.0 + b[1]) + 30.0 * sin(t * 13.0 + b[1])
			var a: float = t + b[0]
			var q := Vector3(cos(a) * r, 95.0 + 28.0 * sin(t * 3.1 + b[1]), sin(a) * r)
			var edge := smoothstep(1.7, 1.2, absf(t))
			if k > 0:
				var up := Vector3.UP * float(b[3])
				for v: Array in [[prev, 0.0, 1.0], [q, 1.0, 1.0], [q + up, 1.0, 0.0], [prev, 0.0, 1.0], [q + up, 1.0, 0.0], [prev + up, 0.0, 0.0]]:
					st.set_color(Color(b[4], edge, 0.0))
					st.set_uv(Vector2((k - 1 + v[1]) / 120.0 + b[4] * 3.0, v[2]))
					st.add_vertex(v[0])
			prev = q
	_aurora = ShaderMaterial.new()
	_aurora.shader = preload("res://scripts/track/aurora.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "Aurora"
	mi.mesh = st.commit()
	mi.mesh.surface_set_material(0, _aurora)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16000.0
	add_child(mi)
	_sky = mi
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 2.2
	var m := _aurora.duplicate() as ShaderMaterial
	m.set_shader_parameter("star", true)
	box.material = m
	mm.mesh = box
	mm.instance_count = 420
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 420:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.10, 1.4)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.5, 1.5)), Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 900.0))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars.extra_cull_margin = 16000.0
	mi.add_child(stars)


func _process(delta: float) -> void:
	super(delta)
	if _sky:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_sky.global_position = cam.global_position
