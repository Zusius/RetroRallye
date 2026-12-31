extends "res://scripts/track/circuit.gd"
## Kirschblütenpass: Japan im Abendrot. Kirschbäume, Torii über der Straße, Lampions, Laternen, Pagode und ein Vulkan.


func grove(p: Vector2) -> String:
	return "cherry_far" if _groves.get_noise_2dv(p) > 0.02 else ""


func _tree_kind(p: Vector3, away: bool) -> String:
	if away and grove(Vector2(p.x, p.z)) == "" and rng.randf() < 0.75:
		return ["spruce", "slim", "small"][rng.randi() % 3]
	return "cherry" if rng.randf() < 0.6 else "cherry_pale"


func _leaves(kind: String) -> Color:
	return Color(0.98, 0.72, 0.82) if kind.begins_with("cherry") else super(kind)


func _scenery() -> void:
	_make_trees()
	for d: float in tb.def.circuit.torii:
		_torii(d)
	var e: Array = tb.def.circuit.pagoda
	_pagoda(land._site(e[0], e[1], e[2]))
	_festival()
	_lanterns()
	_volcano()


func _plants() -> void:
	_trees([[6.2, 9.5, 0.34], [10.5, 16.0, 0.42], [17.0, 25.0, 0.42], [26.0, 40.0, 0.50]])
	_grass(Color(2.1, 1.15, 2.6))


## Torbogen über der Strecke: zwei schräge Säulen, unten ein Querbalken, oben geschwungen mit schwarzem Dach
func _torii(d: float) -> void:
	var t := tb.transform_at(d)
	var x := hw + rail_at + 1.5
	for s: float in [-1.0, 1.0]:
		var foot := t * Vector3(s * x, 0, 0)
		var low := tb.terrain_height_at(foot.x, foot.z) - t.origin.y
		batch.tube(t, Vector3(s * (x - 0.15), (low - 0.6 + 8.2) * 0.5, 0), 0.52, 0.42, 8.2 - low + 0.6, RED, 9, false, Vector3(0, 0, s * 1.6))
		batch.tube(t, Vector3(s * x, low + 0.25, 0), 0.72, 0.68, 0.9, BLACK, 9)
		batch.box(t, Vector3(s * 3.0, 7.05, 0), Vector3(0.34, 0.5, 0.42), RED)
		tb._reserved.append(foot)
		_block(foot, 2.0)
	batch.box(t, Vector3(0, 6.6, 0), Vector3(x * 2.0 + 2.4, 0.62, 0.56), RED)
	batch.box(t, Vector3(0, 7.45, 0), Vector3(1.5, 1.05, 0.30), BLACK)
	batch.box(t, Vector3(0, 7.45, 0), Vector3(1.2, 0.78, 0.36), YELLOW)
	var parts := 8   # Bogen: die Enden heben sich
	for k in parts:
		var a := lerpf(-1.0, 1.0, float(k) / parts)
		var b := lerpf(-1.0, 1.0, float(k + 1) / parts)
		var half := x + 2.6
		var pa := Vector3(a * half, 8.25 + 0.75 * pow(absf(a), 2.4), 0)
		var pb := Vector3(b * half, 8.25 + 0.75 * pow(absf(b), 2.4), 0)
		var turn := Vector3(0, 0, rad_to_deg(atan2(pb.y - pa.y, pb.x - pa.x)))
		var long := pa.distance_to(pb) + 0.05
		batch.box(t, (pa + pb) * 0.5, Vector3(long, 0.70, 0.80), RED, false, turn)
		batch.box(t, (pa + pb) * 0.5 + Vector3.UP * 0.50, Vector3(long + 0.04, 0.34, 1.30), BLACK, false, turn)


## Fünf Dächer übereinander
func _pagoda(t: Transform3D) -> void:
	_block(t.origin, 13.0)
	batch.box(t, Vector3(0, 0.0, 0), Vector3(15, 2.4, 15), Color("8b8a86"))
	var y := 1.2
	for k in 5:
		var w := 9.4 - k * 1.25
		batch.box(t, Vector3(0, y + 1.5, 0), Vector3(w * 0.72, 3.0, w * 0.72), Color("eadfce"))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				batch.box(t, Vector3(sx * w * 0.36, y + 1.5, sz * w * 0.36), Vector3(0.34, 3.0, 0.34), RED)
		for side in 4:
			batch.box(t.rotated_local(Vector3.UP, PI * 0.5 * side), Vector3(0, y + 1.45, w * 0.365), Vector3(w * 0.24, 1.3, 0.08), Color("ffcf7a"), true)
		batch.box(t, Vector3(0, y + 0.22, 0), Vector3(w * 0.98, 0.22, w * 0.98), RED)
		batch.box(t, Vector3(0, y + 3.05, 0), Vector3(w * 1.42, 0.26, w * 1.42), Color("2b3038"))
		batch.tube(t, Vector3(0, y + 3.58, 0), w * 0.98, w * 0.50, 0.85, Color("39404b"), 4, false, Vector3(0, 45, 0))
		y += 4.1
	batch.tube(t, Vector3(0, y + 1.9, 0), 0.16, 0.05, 5.0, YELLOW, 6)
	for k in 5:
		batch.tube(t, Vector3(0, y + 0.6 + k * 0.6, 0), 0.42 - k * 0.05, 0.42 - k * 0.05, 0.12, YELLOW, 8)


## Am Start: bunte Stofffahnen am Rand und Lampionketten über der Straße
func _festival() -> void:
	var cloth := [Color("d2261c"), Color("1f7f86"), Color("f0a81e"), Color("8a3f9c"), Color("e86a9a")]
	var n := 0
	for d: float in [-34.0, -27.0, -20.0, -13.0, -6.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			var i := tb._index_at(fposmod(d, lap))
			var p := _beside(d, side * (hw + rail_at + 1.0))
			if not _is_free(p, 0.5):
				continue
			var t := Transform3D(Basis.looking_at(tb.forwards[i] * Vector3(1, 0, 1), Vector3.UP), p)
			var c: Color = cloth[n % cloth.size()]
			batch.box(t, Vector3(0, 2.6, 0), Vector3(0.08, 5.4, 0.08), Color("e9e4da"))
			batch.box(t, Vector3(side * 0.45, 5.2, 0), Vector3(0.95, 0.06, 0.06), Color("e9e4da"))
			batch.box(t, Vector3(side * 0.48, 3.45, 0), Vector3(0.80, 3.4, 0.05), c)
			batch.box(t, Vector3(side * 0.48, 4.72, 0), Vector3(0.80, 0.42, 0.07), WHITE)
			batch.box(t, Vector3(side * 0.48, 3.45, 0), Vector3(0.34, 0.9, 0.07), WHITE)
			n += 1
	for d: float in [-24.0, -3.0]:
		var t := tb.transform_at(fposmod(d, lap))
		var x := hw + rail_at + 0.7
		for s: float in [-1.0, 1.0]:
			batch.tube(t, Vector3(s * x, 3.2, 0), 0.10, 0.08, 7.2, Color("4b3328"), 6)
		var last := Vector3(-x, 6.6, 0)
		for k in range(1, 13):
			var u := k / 12.0 * 2.0 - 1.0
			var at := Vector3(u * x, 5.5 + 1.1 * u * u, 0)
			var way := at - last
			batch.box(t, (at + last) * 0.5, Vector3(way.length(), 0.04, 0.04), BLACK, false, Vector3(0, 0, rad_to_deg(atan2(way.y, way.x))))
			if k < 12:
				_lampion(t, at + Vector3.DOWN * 0.42, 0.30, k % 3 == 0)
			last = at


func _lampion(t: Transform3D, at: Vector3, r: float, pale: bool) -> void:
	var c := Color("ffe0a0") if pale else Color("ff5a34")
	batch.tube(t, at + Vector3.UP * r * 0.55, r, r * 0.55, r * 1.1, c, 7, true)
	batch.tube(t, at - Vector3.UP * r * 0.55, r * 0.55, r, r * 1.1, c.darkened(0.12), 7, true)
	batch.box(t, at + Vector3.UP * r * 1.15, Vector3(r, r * 0.22, r), BLACK)
	batch.box(t, at - Vector3.UP * r * 1.15, Vector3(r, r * 0.22, r), BLACK)


## Laternen am Rand: abwechselnd Pfahl mit Lampion und Steinlaterne
func _lanterns() -> void:
	var d := 72.0
	var k := 0
	while d < lap - 46.0:
		var i := tb._index_at(d)
		var side := 1.0 if k % 2 == 0 else -1.0
		if absf(tb.curvature[i]) > 0.012:   # in der Kurve innen, außen stehen die Reifen
			side = -signf(tb.curvature[i])
		var p := _beside(d, side * (hw + rail_at + 1.2))
		if _is_free(p, 1.0):
			var t := Transform3D(Basis.looking_at(tb.forwards[i] * Vector3(1, 0, 1), Vector3.UP), p)
			if k % 3 != 2:
				batch.box(t, Vector3(0, 1.55, 0), Vector3(0.14, 3.3, 0.14), Color("3a2a22"))
				batch.box(t, Vector3(-side * 0.40, 3.05, 0), Vector3(0.95, 0.10, 0.10), Color("3a2a22"))
				_lampion(t, Vector3(-side * 0.72, 2.55, 0), 0.32, false)
			else:
				var stone := Color("8f8d88")
				batch.box(t, Vector3(0, 0.10, 0), Vector3(0.95, 0.5, 0.95), stone.darkened(0.12))
				batch.tube(t, Vector3(0, 0.80, 0), 0.24, 0.20, 1.1, stone, 6)
				batch.box(t, Vector3(0, 1.42, 0), Vector3(0.80, 0.18, 0.80), stone)
				batch.box(t, Vector3(0, 1.74, 0), Vector3(0.46, 0.48, 0.46), Color("ffd890"), true)
				batch.tube(t, Vector3(0, 2.18, 0), 0.74, 0.16, 0.44, stone.darkened(0.06), 6)
				batch.tube(t, Vector3(0, 2.50, 0), 0.12, 0.05, 0.26, stone, 5)
			tb._reserved.append(p)
		d += 23.0
		k += 1


## Großer Berg mit Schneekappe in der Ferne, in Blickrichtung der Startgeraden
func _volcano() -> void:
	var f := tb.forwards[0] * Vector3(1, 0, 1)
	var c := tb.points[0] + f.rotated(Vector3.UP, 0.42) * 1950.0
	c.y = 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[980.0, -20.0], [620.0, 130.0], [390.0, 270.0], [235.0, 405.0], [135.0, 520.0], [84.0, 590.0], [60.0, 575.0]]
	var seg := 22
	var at := func(r: int, k: int) -> Vector3:
		var a := TAU * k / seg
		var wob := 1.0 + 0.07 * sin(k * 2.4 + r * 1.3) + 0.05 * sin(k * 5.1)
		return c + Vector3(cos(a) * rings[r][0] * wob, rings[r][1] + 9.0 * sin(k * 3.7 + r), sin(a) * rings[r][0] * wob)
	for r in rings.size() - 1:
		for k in seg:
			var q := [at.call(r, k), at.call(r, (k + 1) % seg), at.call(r + 1, (k + 1) % seg), at.call(r + 1, k)]
			for tri: Array in [[0, 1, 2], [0, 2, 3]]:
				var mid: float = (q[tri[0]].y + q[tri[1]].y + q[tri[2]].y) / 3.0
				var snow := mid > 395.0 + 45.0 * sin(k * 2.9)
				var col := Color("f2eff4") if snow else Color("5d5f86").lerp(Color("6f6f94"), clampf(mid / 400.0, 0.0, 1.0))
				for v: int in tri:
					st.set_color(col)
					st.add_vertex(q[v])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Volcano"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.disable_fog = true   # der Dunst steckt schon in den Farben, sonst verschwindet er ganz
	mi.mesh.surface_set_material(0, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tb._gen.add_child(mi)


func _make_trees() -> void:
	var bark := tb._mat(tb._tex_noise(16, Color(0.30, 0.20, 0.17), 0.07, 305), true)
	for w: Array in [["cherry", Color(0.98, 0.66, 0.78), 0.10, 306], ["cherry_pale", Color(1.0, 0.82, 0.88), 0.07, 307]]:
		land._meshes[w[0]] = _cherry(tb._mat(tb._tex_noise(16, w[1], w[2], w[3]), true), bark)
	var far := SurfaceTool.new()
	far.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[0.0, 4.4, 0.0, 3.0, 2.1], [1.5, 3.8, 0.8, 2.0, 1.5]]:
		far.append_from(_ball(5), 0, Transform3D(Basis().scaled(Vector3(b[3], b[4], b[3])), Vector3(b[0], b[1], b[2])))
	land._meshes["cherry_far"] = land._with_trunk(far, tb._mat(tb._tex_noise(16, Color(0.96, 0.68, 0.80), 0.08, 308), true), 0.30, 3.4, bark)


func _ball(seg := 7) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = seg
	s.rings = 3
	return s


## Kirschbaum: kurzer Stamm, der sich in drei Äste teilt, darüber flache Blütenwolken
func _cherry(blossom: Material, bark: Material) -> ArrayMesh:
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Array in [[0.0, 5.7, 0.0, 2.3, 1.25], [1.9, 4.6, 0.7, 1.75, 1.0], [-1.7, 4.8, 1.0, 1.8, 1.05], [-0.5, 4.5, -1.9, 1.75, 1.0], [1.3, 5.3, -1.3, 1.5, 0.95], [-0.2, 6.6, 0.4, 1.3, 0.75], [2.7, 3.9, -0.6, 1.0, 0.65], [-2.6, 3.9, -0.4, 1.05, 0.65]]:
		crown.append_from(_ball(), 0, Transform3D(Basis(Vector3.UP, b[0] * 1.7).scaled(Vector3(b[3], b[4], b[3])), Vector3(b[0], b[1], b[2])))
	var mesh := crown.commit()
	mesh.surface_set_material(0, blossom)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in [[Vector3(0, -0.3, 0), Vector3(0.12, 2.2, 0.05), 0.36, 0.26], [Vector3(0.12, 2.1, 0.05), Vector3(1.7, 4.3, 0.6), 0.20, 0.10],
			[Vector3(0.10, 2.1, 0.05), Vector3(-1.5, 4.5, 0.9), 0.20, 0.10], [Vector3(0.12, 2.1, 0.0), Vector3(-0.4, 4.4, -1.7), 0.18, 0.09], [Vector3(0.12, 2.1, 0.0), Vector3(0.1, 5.2, 0.0), 0.18, 0.09]]:
		var c := CylinderMesh.new()
		c.bottom_radius = e[2]
		c.top_radius = e[3]
		c.height = (e[1] - e[0]).length()
		c.radial_segments = 5
		c.rings = 0
		var y: Vector3 = (e[1] - e[0]).normalized()
		var x := y.cross(Vector3.FORWARD).normalized()
		st.append_from(c, 0, Transform3D(Basis(x, y, x.cross(y)), (e[0] + e[1]) * 0.5))
	st.commit(mesh)
	mesh.surface_set_material(1, bark)
	return mesh
