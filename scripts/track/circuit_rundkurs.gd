extends "res://scripts/track/circuit.gd"
## Klassischer Rundkurs: breit, sonnig, viel Platz. Kiesbetten vor den Reifenstapeln, Boxengebäude, Tribünen, ein Bogen
## in Form eines Reifens über der Straße, Fahrerlager und Ballons.

const CLOTH := [Color("d2261c"), Color("1f6fd6"), Color("ffc21e"), Color("2f9a52"), Color("ff7a1c")]
const GRAVEL := Color(0.80, 0.70, 0.50)
const TRAP := Vector2(1.5, 8.7)       ## Kiesbett: so weit neben dem Rand fängt es an und hört es auf (m)

var _pit := {}                        ## Boxengebäude: {d, side}


func _setup() -> void:
	GRASS = [Color(0.27, 0.46, 0.19), Color(0.38, 0.58, 0.25)]
	ASPHALT = [Color(0.350, 0.355, 0.385), Color(0.295, 0.298, 0.325), Color(0.395, 0.400, 0.430)]
	VERGE = [Color(0.33, 0.48, 0.24), Color(0.40, 0.44, 0.33)]
	tires_at = 9.6
	rail_at = 11.2


func _scenery() -> void:
	_traps()
	_pits()
	for s: Array in [[20.0, 40.0], [148.0, 34.0], [318.0, 34.0], [505.0, 34.0], [735.0, 34.0], [905.0, 30.0], [1075.0, 34.0], [1290.0, 34.0]]:
		_stand_outside(s[0], s[1])
	_tire_arch(400.0)
	_tire_arch(1010.0)
	_banners()
	_marshals()
	_balloons()


func _plants() -> void:
	_trees([[17.0, 24.0, 0.10], [25.0, 34.0, 0.24], [34.0, 48.0, 0.42]])
	_grass(Color(1.5, 1.5, 0.75), 2, rail_at + 0.6)   # davor ist gemäht


func _tree_kind(p: Vector3, _away: bool) -> String:
	var birch := _groves.get_noise_2d(p.x, p.z) > 0.0
	return ["birch", "birch", "small"][rng.randi() % 3] if birch else ["spruce", "slim", "small"][rng.randi() % 3]


func _leaves(kind: String) -> Color:
	return Color(0.52, 0.55, 0.20) if kind == "birch" else super(kind)


## Kies außen an jeder Kurve bis kurz vor die Reifen: langsamer Boden, zu den Enden hin läuft er spitz aus
func _traps() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: Dictionary in corners:
		var a: float = z.wall.x + 2.0
		var b: float = z.wall.y + 5.0
		var n := int((b - a) / 2.0)
		var rows := []
		for k in n + 1:
			var t := float(k) / n
			var wide := smoothstep(0.0, 0.16, t) * (1.0 - smoothstep(0.80, 1.0, t))
			var row := []
			for u in 5:
				row.append(_beside(lerpf(a, b, t), z.side * (hw + TRAP.x + (TRAP.y - TRAP.x) * wide * u / 4.0)) + Vector3.UP * 0.035)
			rows.append(row)
		for k in n:
			for u in 4:
				var q := [rows[k][u], rows[k][u + 1], rows[k + 1][u + 1], rows[k + 1][u]]
				for v: int in ([0, 2, 1, 0, 3, 2] if z.side > 0.0 else [0, 1, 2, 0, 2, 3]):
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(q[v].x, q[v].z) / 4.0)
					st.add_vertex(q[v])
	var mesh := st.commit()
	mesh.surface_set_material(0, tb._mat(tb._tex_noise(32, GRAVEL, 0.07, 320)))
	tb._add_mesh_and_trimesh(tb._static_body("GravelTrap", "gravel"), mesh)


## Boxengebäude an der Startgeraden: Tore, Balkon, verglaster Turm
func _pits() -> void:
	const LONG := 46.0
	for side: float in [-1.0, 1.0]:
		var t: Transform3D = land._site(4.0, side, hw + rail_at + 8.5)
		if not _fits(t, Vector2(LONG * 0.5, 7.0), rail_at + 1.0):
			continue
		_pit = {"d": 4.0, "side": side}
		_block(t.origin, LONG * 0.6)
		batch.box(t, Vector3(0, 2.3, 1.0), Vector3(LONG, 5.0, 11.0), Color("e3e7eb"))
		batch.box(t, Vector3(0, 5.05, 0.0), Vector3(LONG + 1.0, 0.45, 13.0), Color("c9281f"))
		for k in 9:
			var x := (k - 4) * 5.0
			batch.box(t, Vector3(x, 1.75, -4.55), Vector3(4.2, 3.5, 0.12), Color("23262e") if k % 3 else Color("3f4551"))
			batch.box(t, Vector3(x, 3.95, -4.60), Vector3(4.2, 0.55, 0.10), CLOTH[k % CLOTH.size()])
			for y in 3:
				batch.box(t, Vector3(x, 0.8 + y * 0.9, -4.62), Vector3(4.2, 0.06, 0.06), Color("59606d"))
		for k in 24:   # Geländer
			batch.box(t, Vector3(-LONG * 0.5 + 0.4 + k * (LONG - 0.8) / 23.0, 5.8, -6.2), Vector3(0.07, 1.1, 0.07), WHITE)
		batch.box(t, Vector3(0, 6.35, -6.2), Vector3(LONG, 0.09, 0.09), WHITE)
		batch.box(t, Vector3(0, 7.4, 1.5), Vector3(LONG * 0.62, 4.4, 8.0), Color("eef1f4"))
		batch.box(t, Vector3(0, 7.5, -2.55), Vector3(LONG * 0.60, 2.0, 0.14), Color("20304e"))
		for k in 10:
			batch.box(t, Vector3((k - 4.5) * 2.8, 7.5, -2.62), Vector3(0.14, 2.0, 0.10), Color("eef1f4"))
		batch.box(t, Vector3(0, 9.8, 1.0), Vector3(LONG * 0.66, 0.35, 10.0), Color("c9281f"))
		batch.box(t, Vector3(LONG * 0.40, 9.6, 1.5), Vector3(5.0, 9.6, 5.0), Color("e3e7eb"))
		batch.box(t, Vector3(LONG * 0.40, 13.0, 1.5), Vector3(5.6, 1.9, 5.6), Color("20304e"))
		batch.box(t, Vector3(LONG * 0.40, 14.2, 1.5), Vector3(6.0, 0.4, 6.0), Color("c9281f"))
		batch.box(t, Vector3(LONG * 0.40, 17.2, 1.5), Vector3(0.12, 5.8, 0.12), STEEL)
		batch.box(t, Vector3(LONG * 0.40 + 1.0, 19.4, 1.5), Vector3(2.0, 1.2, 0.06), Color("ffc21e"))
		_paddock(t, LONG)
		return


## Fahrerlager hinter den Boxen: Sattelzüge und bunte Zelte
func _paddock(t: Transform3D, long: float) -> void:
	for k in 7:
		var x := -long * 0.5 + 4.0 + k * 6.4
		var c: Color = CLOTH[(k * 2) % CLOTH.size()]
		var at := t.translated_local(Vector3(x, 0, 19.0 + (k % 2) * 1.5))
		if not float(tb.nearest(at.origin.x, at.origin.z).dist) > hw + rail_at + 10.0:
			continue
		at.origin.y = tb.terrain_height_at(at.origin.x, at.origin.z)
		if k % 3 == 2:
			batch.prism(at, Vector3(0, 3.6, 0), Vector3(5.4, 1.6, 6.0), c)
			for sx: float in [-2.4, 2.4]:
				for sz: float in [-2.7, 2.7]:
					batch.box(at, Vector3(sx, 1.4, sz), Vector3(0.12, 2.9, 0.12), WHITE)
		else:
			batch.box(at, Vector3(0, 2.2, 0.8), Vector3(2.5, 2.8, 9.0), WHITE)
			batch.box(at, Vector3(0, 2.0, 0.8), Vector3(2.54, 0.9, 9.04), c)
			batch.box(at, Vector3(0, 1.6, -5.2), Vector3(2.4, 2.4, 2.2), c)
			batch.box(at, Vector3(0, 2.2, -6.33), Vector3(2.0, 0.8, 0.08), Color("20304e"))
			for z: float in [-5.2, 2.0, 3.4]:
				batch.box(at, Vector3(0, 0.5, z), Vector3(2.5, 0.95, 0.95), BLACK)


## Bogen über der Straße, der aussieht wie ein halber Reifen
func _tire_arch(d: float) -> void:
	var t := tb.transform_at(d)
	var r := hw + rail_at + 1.6
	var parts := 22
	for k in parts:
		var a := PI * (k + 0.5) / parts
		var at := Vector3(cos(a) * r, sin(a) * r * 0.62 - 0.4, 0)
		var way := Vector3(-sin(a) * r, cos(a) * r * 0.62, 0)
		var long := way.length() * PI / parts + 0.12
		var turn := Vector3(0, 0, rad_to_deg(atan2(way.y, way.x)))
		batch.box(t, at, Vector3(long, 1.7, 3.4), Color("22222a"), false, turn)
		batch.box(t, at * 0.93, Vector3(long, 0.28, 3.0), Color("ffc21e"), false, turn)
		for z: float in [-1.2, 0.0, 1.2]:   # Profilblöcke
			batch.box(t, at + at.normalized() * 0.92, Vector3(long * 0.55, 0.34, 0.7), Color("16161b"), false, turn)
			if k % 2:
				batch.box(t, at + at.normalized() * 0.92 + Vector3(0, 0, z), Vector3(long * 0.55, 0.34, 0.6), Color("30303a"), false, turn)
	for s: float in [-1.0, 1.0]:
		_block(t * Vector3(s * r, 0, 0), 3.0)
	var root := Node3D.new()
	root.name = "ArchText"
	root.transform = t
	tb._gen.add_child(root)
	var img := Image.create(96, 13, false, Image.FORMAT_RGBA8)
	img.fill(Color("22222a"))
	tb._paint_text(img, "GROUP P", 3, 1, Color("ffc21e"))
	tb._gate_panel(root, img, 15.0, Vector3(0, r * 0.62 - 0.45, 0), 1.78)


## Bunte Banden an den Leitplanken und Fahnen am Start
func _banners() -> void:
	var d := 30.0
	var k := 0
	while d < lap - 20.0:
		var i := tb._index_at(d)
		var side := 1.0 if tb.curvature[i] > 0.0 else -1.0
		if absf(tb.curvature[i]) > 0.004 and k % 3 != 2:
			var a := _beside(d - 2.4, side * (hw + rail_at + 0.35))
			var b := _beside(d + 2.4, side * (hw + rail_at + 0.35))
			if float(tb.nearest(a.x, a.z).dist) > hw + rail_at - 0.6:
				var way := b - a
				var t := Transform3D(Basis.looking_at(way.normalized(), Vector3.UP), (a + b) * 0.5)
				batch.box(t, Vector3(0, 0.62, 0), Vector3(0.10, 0.95, way.length()), CLOTH[k % CLOTH.size()])
				batch.box(t, Vector3(-side * 0.02, 0.62, 0), Vector3(0.12, 0.30, way.length() * 0.72), WHITE)
		d += 7.0
		k += 1
	for f in 8:
		for side: float in [-1.0, 1.0]:
			var p := _beside(-24.0 + f * 6.0, side * (hw + rail_at + 1.1))
			if not _is_free(p, 0.4) and _pit.get("side", 0.0) != side:
				continue
			var i := tb._index_at(fposmod(-24.0 + f * 6.0, lap))
			var t := Transform3D(Basis.looking_at(tb.forwards[i] * Vector3(1, 0, 1), Vector3.UP), p)
			batch.box(t, Vector3(0, 3.4, 0), Vector3(0.10, 7.0, 0.10), WHITE)
			batch.box(t, Vector3(side * 0.95, 6.1, 0), Vector3(1.8, 1.2, 0.05), CLOTH[f % CLOTH.size()])


## Streckenposten: kleine Hütten mit Flagge
func _marshals() -> void:
	var d := 95.0
	while d < lap - 60.0:
		var i := tb._index_at(d)
		var side := -signf(tb.curvature[i]) if tb.curvature[i] != 0.0 else 1.0
		var t: Transform3D = land._site(d, side, hw + rail_at - 3.0)
		if _is_free(t.origin, 1.5) and float(tb.nearest(t.origin.x, t.origin.z).dist) > hw + 5.0:
			batch.box(t, Vector3(0, 1.0, 0), Vector3(1.9, 2.0, 1.7), Color("ff7a1c"))
			batch.box(t, Vector3(0, 1.35, -0.87), Vector3(1.4, 0.7, 0.06), Color("20304e"))
			batch.box(t, Vector3(0, 2.1, 0), Vector3(2.3, 0.2, 2.1), WHITE)
			batch.box(t, Vector3(0.8, 3.0, -0.6), Vector3(0.06, 1.8, 0.06), WHITE)
			batch.box(t, Vector3(0.4, 3.6, -0.6), Vector3(0.8, 0.55, 0.04), Color("ffc21e"))
			_block(t.origin, 1.8)
			land._solid(t, Vector3(0, 1.0, 0), Vector3(1.9, 2.0, 1.7))
		d += 170.0


## Drei Heißluftballons am Himmel
func _balloons() -> void:
	var c := tb.points[0]
	for e: Array in [[Vector3(-210, 118, -330), 15.0, 0], [Vector3(190, 150, -560), 18.0, 1], [Vector3(-420, 175, 90), 17.0, 3]]:
		var t := Transform3D(Basis(Vector3.UP, e[1]), c + e[0])
		var r: float = e[1]
		var rings := [[0.10, -1.05], [0.42, -0.72], [0.80, -0.25], [0.96, 0.18], [0.84, 0.58], [0.52, 0.86], [0.05, 1.0]]
		for k in rings.size() - 1:
			var y0: float = rings[k][1]
			var y1: float = rings[k + 1][1]
			batch.tube(t, Vector3(0, (y0 + y1) * 0.5 * r, 0), rings[k][0] * r, rings[k + 1][0] * r, (y1 - y0) * r, CLOTH[e[2]] if k % 2 else WHITE, 12)
		batch.box(t, Vector3(0, -1.42 * r, 0), Vector3(2.6, 2.0, 2.6), Color("7a5230"))
		for sx: float in [-1.1, 1.1]:
			for sz: float in [-1.1, 1.1]:
				batch.box(t, Vector3(sx, -1.18 * r, sz), Vector3(0.12, 0.40 * r, 0.12), Color("4a3524"))
