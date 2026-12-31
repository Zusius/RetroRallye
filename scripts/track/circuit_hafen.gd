extends "res://scripts/track/circuit.gd"
## Hafenring bei Nacht: Betonmauern auf beiden Seiten, Flutlicht, Containerstapel, Verladekräne an der Kaikante, davor
## ein Frachter, dahinter die Lichter der Stadt. Alles ist eben; auf einer Seite liegt das Wasser.

const Coast := preload("res://scripts/track/coast.gd")
const PAINTS := [Color("a8321f"), Color("1f5a9c"), Color("2b7d50"), Color("c97f1c"), Color("6d3580"), Color("8a909a"), Color("bfa022"), Color("1f7f86")]
const LAMP := Color("ffe9b8")
const CONCRETE := Color("a9adb4")
const DARK := Color("2b2f39")
const ORANGE := Color("d8661c")
const SLAB := 13.0                    ## so breit ist der Betonstreifen an der Kaikante (m)
const SEA := -2.4                     ## Wasserspiegel gegenüber dem Kai (m)

var ground := 3.0
var quay := 0.0                       ## x der Kaikante, größer = Wasser
var box := Rect2()                    ## Umriss der Strecke


func _setup() -> void:
	GRASS = [Color(0.235, 0.245, 0.275), Color(0.275, 0.285, 0.315)]
	ASPHALT = [Color(0.250, 0.255, 0.285), Color(0.205, 0.210, 0.235), Color(0.300, 0.305, 0.335)]
	VERGE = [Color(0.36, 0.37, 0.40), Color(0.31, 0.32, 0.35)]
	KERB = [Color("e8b81c"), BLACK]
	tires_at = 2.5
	rail_at = 3.5
	board_at = 4.2
	crowd_light = Color(0.62, 0.62, 0.70)
	ground = tb.points[0].y
	box = Rect2(Vector2(tb.points[0].x, tb.points[0].z), Vector2.ZERO)
	for p in tb.points:
		box = box.expand(Vector2(p.x, p.z))
	quay = box.end.x + hw + rail_at + 21.0


func shape(p: Vector2, _q: Dictionary, _y: float) -> float:
	return lerpf(ground, ground - 9.0, smoothstep(-9.0, -1.0, p.x - quay))


func hills(p: Vector2) -> float:
	return 0.35 * smoothstep(60.0, 700.0, box.position.x - p.x)


func grove(_p: Vector2) -> String:
	return "-"


## Betonplatten mit Fugen und Ölflecken
func floor_tex() -> Texture2D:
	var r := tb._px_rng(231)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := Color(0.285, 0.295, 0.325)
			if x == 0 or y == 0:
				c = Color(0.17, 0.175, 0.20)
			elif r.randf() < 0.10:
				c = Color(0.235, 0.24, 0.27)
			elif Vector2(x - 21, y - 11).length() < 4.0 + r.randf() * 2.0:
				c = Color(0.215, 0.22, 0.245)
			img.set_pixel(x, y, tb._vary(c, r, 0.012))
	return tb._img_tex(img)


func _scenery() -> void:
	_quay_wall()
	_water()
	for s: Array in [[14.0, 38.0], [300.0, 34.0], [560.0, 34.0], [820.0, 30.0], [1000.0, 34.0]]:
		_stand_outside(s[0], s[1])
	_cranes()
	_ship(Transform3D(Basis(), Vector3(quay + 19.0, ground + SEA, tb.points[0].z - 60.0)))
	_floodlights()
	_halls()
	_containers()
	_city()
	_stars()


func _plants() -> void:
	pass


# --- Rand -------------------------------------------------------------------

## Statt Leitplanken eine durchgehende Mauer, rot und weiß gestrichen
func _rails() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var d := 0.0
		var k := 0
		while d < lap:
			var to := minf(d + 2.0, lap)
			var c := RED if (k / 2) % 2 == 0 else WHITE
			var prof: Array[Vector2] = [Vector2(-0.32, 0.0), Vector2(-0.30, 0.22), Vector2(-0.13, 0.50), Vector2(-0.11, 1.02), Vector2(0.11, 1.02), Vector2(0.32, 0.0)]
			for j in prof.size() - 1:
				var tone: Color = [CONCRETE.darkened(0.25), CONCRETE, c, c.lightened(0.08), CONCRETE.darkened(0.3)][j]
				var a: Vector3 = _beside(d, side * (hw + rail_at + prof[j].x)) + Vector3.UP * prof[j].y
				var b: Vector3 = _beside(d, side * (hw + rail_at + prof[j + 1].x)) + Vector3.UP * prof[j + 1].y
				var e: Vector3 = _beside(to, side * (hw + rail_at + prof[j + 1].x)) + Vector3.UP * prof[j + 1].y
				var f: Vector3 = _beside(to, side * (hw + rail_at + prof[j].x)) + Vector3.UP * prof[j].y
				var n: Vector3 = (b - a).cross(f - a).normalized() * side
				var q := [a, b, e, f]
				for v: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
					st.set_color(tone)
					st.set_normal(n)
					st.set_uv(Vector2(d if v < 2 else to, prof[j if v in [0, 3] else j + 1].y + j) * 0.5)
					st.add_vertex(q[v])
			d = to
			k += 1
		_wall("ConcreteWall", 0.0, lap, side, hw + rail_at - 0.30, 1.1, 0.25, false)
	var mi := MeshInstance3D.new()
	mi.name = "Walls"
	mi.mesh = st.commit()
	var m := tb._mat(tb._tex_noise(16, Color(0.94, 0.94, 0.94), 0.06, 331), true)
	m.vertex_color_is_srgb = true
	mi.mesh.surface_set_material(0, m)
	tb._gen.add_child(mi)


## Masten mit Flutlicht, abwechselnd links und rechts
func _floodlights() -> void:
	var d := 8.0
	var k := 0
	while d < lap - 12.0:
		var side := 1.0 if k % 2 == 0 else -1.0
		var i := tb._index_at(d)
		var t: Transform3D = land._site(d, side, hw + rail_at + 1.3)   # -Z zeigt zur Straße
		if _is_free(t.origin, 0.6) and float(tb.nearest(t.origin.x, t.origin.z).dist) > hw + rail_at + 0.8:
			batch.tube(t, Vector3(0, 5.8, 0), 0.20, 0.12, 11.8, Color("5b616d"), 6)
			batch.box(t, Vector3(0, 11.6, -0.7), Vector3(0.16, 0.16, 1.8), Color("5b616d"))
			batch.box(t, Vector3(0, 11.75, -1.5), Vector3(2.6, 0.55, 0.9), DARK, false, Vector3(28, 0, 0))
			for x: float in [-0.85, 0.0, 0.85]:
				batch.box(t, Vector3(x, 11.48, -1.66), Vector3(0.66, 0.16, 0.66), LAMP, true, Vector3(28, 0, 0))
			var l := SpotLight3D.new()
			tb._gen.add_child(l)
			l.look_at_from_position(t * Vector3(0, 11.3, -1.7), tb._point_at(d) + tb._right_at(i) * side * -1.5, Vector3.UP)
			l.light_color = Color(1.0, 0.92, 0.76)
			l.light_energy = 21.0
			l.spot_range = 34.0
			l.spot_angle = 62.0
			l.spot_attenuation = 0.8
			l.spot_angle_attenuation = 0.9
			l.light_specular = 0.25
			l.distance_fade_enabled = true
			l.distance_fade_begin = 150.0
			l.distance_fade_length = 40.0
		d += 31.0
		k += 1


# --- Kai und Wasser ---------------------------------------------------------

func _quay_wall() -> void:
	var long := box.size.y + 900.0
	var at := Vector3(quay - SLAB * 0.5, ground - 4.94, box.get_center().y)
	batch.box(Transform3D(Basis(), at), Vector3.ZERO, Vector3(SLAB, 10.0, long), Color("6d727c"))
	batch.box(Transform3D(Basis(), at), Vector3(SLAB * 0.5 - 0.3, 5.12, 0), Vector3(0.6, 0.28, long), Color("c9a21c"))
	land._solid(Transform3D(Basis(), at), Vector3.ZERO, Vector3(SLAB, 10.0, long))
	for x: float in [-3.6, -9.8]:   # Schienen der Kräne
		batch.box(Transform3D(Basis(), Vector3(quay + x, ground + 0.10, box.get_center().y)), Vector3.ZERO, Vector3(0.16, 0.12, long), DARK)
	var z := box.position.y - 120.0
	while z < box.end.y + 120.0:
		var t := Transform3D(Basis(), Vector3(quay - 1.1, ground, z))
		batch.tube(t, Vector3(0, 0.45, 0), 0.34, 0.28, 0.9, BLACK, 8)
		batch.tube(t, Vector3(0, 0.92, 0), 0.44, 0.44, 0.16, BLACK, 8)
		batch.box(t, Vector3(1.22, -1.0, 6.0), Vector3(0.34, 1.7, 0.9), BLACK)
		z += 12.0


func _water() -> void:
	var mat := Coast.water_material()
	mat.set_shader_parameter("deep", Color(0.045, 0.075, 0.16))
	mat.set_shader_parameter("shallow", Color(0.07, 0.12, 0.22))
	mat.set_shader_parameter("swell", 0.22)
	mat.set_shader_parameter("foam", 0.45)
	var c := box.get_center().y
	for e: Array in [[quay - 1.0, quay + 320.0, 420.0, 12.0], [quay + 316.0, quay + 2400.0, 2200.0, 130.0], ]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := int((e[1] - e[0]) / e[3])
		var nz := int(e[2] * 2.0 / e[3])
		for iz in nz + 1:
			for ix in nx + 1:
				var x: float = e[0] + ix * e[3]
				st.set_color(Color(1, 0, 0) if e[3] < 50.0 else Color(0, 0, 0))
				st.set_uv2(Vector2(x - quay + 3.0, 0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x, ground + SEA - (0.0 if e[3] < 50.0 else 0.35), c - e[2] + iz * e[3]))
		for iz in nz:
			for ix in nx:
				var a := iz * (nx + 1) + ix
				for v: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
					st.add_index(v)
		var mi := MeshInstance3D.new()
		mi.name = "Sea"
		mi.mesh = st.commit()
		mi.mesh.surface_set_material(0, mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tb._gen.add_child(mi)


## Verladekräne: vier Beine auf Schienen, langer Ausleger übers Wasser, rote Warnlichter
func _cranes() -> void:
	for k in 4:
		var z := lerpf(box.position.y + 20.0, box.end.y - 10.0, k / 3.0)
		var t := Transform3D(Basis(), Vector3(quay - 6.7, ground, z))
		for sx: float in [-3.1, 3.1]:
			for sz: float in [-6.0, 6.0]:
				batch.box(t, Vector3(sx, 14.0, sz), Vector3(1.0, 28.0, 1.0), ORANGE)
				batch.box(t, Vector3(sx, 0.55, sz), Vector3(1.5, 1.1, 3.0), DARK)
			batch.box(t, Vector3(sx, 9.0, 0), Vector3(0.7, 0.8, 12.0), ORANGE)
		for y: float in [14.0, 27.6]:
			for sz: float in [-6.0, 6.0]:
				batch.box(t, Vector3(0, y, sz), Vector3(6.4, 0.9, 0.9), ORANGE)
		for sz: float in [-2.2, 2.2]:
			batch.box(t, Vector3(10.0, 28.8, sz), Vector3(62.0, 1.3, 0.7), WHITE)
		for q in 11:
			batch.box(t, Vector3(-18.0 + q * 5.6, 28.8, 0), Vector3(0.4, 0.8, 4.6), WHITE)
		batch.box(t, Vector3(-14.0, 31.0, 0), Vector3(9.0, 3.6, 5.6), Color("e3e6ea"))
		batch.box(t, Vector3(-9.45, 31.2, 0), Vector3(0.1, 1.4, 4.0), LAMP, true)
		batch.box(t, Vector3(0, 35.0, 0), Vector3(1.2, 12.5, 1.2), ORANGE)
		for e: Array in [[Vector3(0, 41, 0), Vector3(38, 29.6, 0)], [Vector3(0, 41, 0), Vector3(-19, 29.6, 0)]]:
			var way: Vector3 = e[1] - e[0]
			batch.box(t, (e[0] + e[1]) * 0.5, Vector3(way.length(), 0.22, 0.22), DARK, false, Vector3(0, 0, rad_to_deg(atan2(way.y, way.x))))
		for q: Vector3 in [Vector3(0, 41.6, 0), Vector3(41, 30.0, 0), Vector3(-21, 30.0, 0)]:
			batch.box(t, q, Vector3(0.9, 0.9, 0.9), Color(1.0, 0.18, 0.12), true)
		var hook := 14.0 + (k * 7) % 16
		batch.box(t, Vector3(hook, 27.4, 0), Vector3(3.0, 1.6, 3.6), DARK)
		var low := 12.0 + (k * 5) % 9
		for sx: float in [-1.0, 1.0]:
			batch.box(t, Vector3(hook + sx, (27.0 + low) * 0.5, 0), Vector3(0.10, 27.0 - low, 0.10), DARK)
		_container(t.translated_local(Vector3(hook, low - 2.6, 0)), 0, PAINTS[(k * 3) % PAINTS.size()], false)
		for q in 6:   # Strahler unter dem Ausleger
			batch.box(t, Vector3(-12.0 + q * 9.0, 27.9, 0), Vector3(1.0, 0.24, 1.0), LAMP, true)
		_block(t.origin, 8.0)


## Frachter: dunkler Rumpf mit rotem Wasserpass, hinten die Brücke, davor Container
func _ship(t: Transform3D) -> void:
	const LONG := 168.0
	batch.box(t, Vector3(0, 3.6, 0), Vector3(24, 11.5, LONG), Color("22283a"))
	batch.box(t, Vector3(0, -0.2, 0), Vector3(24.2, 2.6, LONG + 0.2), Color("7a2018"))
	for k in 6:   # Bug läuft spitz zu
		var w := 24.0 * (1.0 - pow((k + 1) / 7.0, 1.7))
		batch.box(t, Vector3(0, 4.0 + k * 0.22, -LONG * 0.5 - 2.0 - k * 4.0), Vector3(w, 11.6 + k * 0.45, 4.1), Color("22283a"))
	batch.box(t, Vector3(0, 9.7, 0), Vector3(24.4, 0.7, LONG), Color("d8d4c6"))
	batch.box(t, Vector3(0, 19.0, LONG * 0.5 - 14.0), Vector3(20.0, 19.0, 12.0), Color("e6e8ea"))
	batch.box(t, Vector3(0, 27.0, LONG * 0.5 - 15.0), Vector3(28.0, 3.4, 8.0), Color("e6e8ea"))
	batch.box(t, Vector3(0, 27.4, LONG * 0.5 - 19.1), Vector3(26.0, 1.4, 0.2), LAMP, true)
	for y in 5:
		for q in 7:
			if (y * 3 + q * 5) % 4 != 0:
				batch.box(t, Vector3(-10.06, 12.6 + y * 2.9, LONG * 0.5 - 18.6 + q * 1.5), Vector3(0.12, 1.0, 0.8), LAMP, true)
				batch.box(t, Vector3(-7.5 + q * 2.5, 12.6 + y * 2.9, LONG * 0.5 - 20.06), Vector3(1.2, 1.0, 0.12), LAMP, true)
	batch.box(t, Vector3(0, 32.0, LONG * 0.5 - 9.0), Vector3(6.0, 8.0, 5.0), Color("c9281f"))
	for row in 9:
		for col in 6:
			var high := 1 + (row * 7 + col * 3) % 4
			for y in high:
				batch.box(t, Vector3(-9.6 + col * 3.85, 11.5 + y * 2.7, -LONG * 0.5 + 8.0 + row * 14.6), Vector3(3.6, 2.6, 13.6), PAINTS[(row * 5 + col * 3 + y * 2) % PAINTS.size()])
	for q in 16:   # Lichterkette an der Reling
		batch.box(t, Vector3(-12.3, 11.2, -LONG * 0.5 + 4.0 + q * 10.4), Vector3(0.3, 0.3, 0.3), LAMP, true)


# --- Land -------------------------------------------------------------------

## Ein Container; ribs = Sicken an den Längsseiten, nur in der Nähe zu sehen
func _container(t: Transform3D, level: int, c: Color, ribs: bool) -> void:
	var m := Vector3(0, 1.32 + level * 2.64, 0)
	batch.box(t, m, Vector3(2.5, 2.6, 12.0), c)
	if not ribs:
		return
	for q in 9:
		for s: float in [-1.27, 1.27]:
			batch.box(t, m + Vector3(s, 0, -5.3 + q * 1.32), Vector3(0.09, 2.3, 0.42), c.darkened(0.22))
	for e: float in [-6.03, 6.03]:
		for s: float in [-0.6, 0.6]:
			batch.box(t, m + Vector3(s, 0, e), Vector3(1.1, 2.4, 0.08), c.darkened(0.14))


## Stapel in Reihen, dazwischen Gassen; nah an der Strecke mit Einzelheiten
func _containers() -> void:
	var area := box.grow(78.0)
	var z := area.position.y
	var row := 0
	while z < area.end.y:
		var x := area.position.x
		while x < minf(area.end.x, quay - SLAB - 9.0):
			var c := Vector3(x + rng.randf_range(-0.22, 0.22), ground, z + rng.randf_range(-0.4, 0.4))
			x += 3.1 if rng.randf() < 0.72 else 9.5
			var open := quay - c.x < 48.0   # zum Wasser hin bleibt der Blick frei
			if rng.randf() > (0.16 if open else 0.72):
				continue
			var near := INF
			for e: float in [-6.4, 0.0, 6.4]:
				near = minf(near, float(tb.nearest(c.x, c.z + e).dist))
			if near < hw + rail_at + 5.0 or not _is_free(c, 6.5):
				continue
			var high := 1 if open else 1 + (rng.randi() % 4 if near > hw + 16.0 else rng.randi() % 2)
			for y in high:
				_container(Transform3D(Basis(), c), y, PAINTS[rng.randi() % PAINTS.size()], near < 46.0)
		z += 14.2 if row % 2 == 0 else 19.0
		row += 1


## Lagerhallen auf der Landseite mit Neonschrift und erleuchteten Toren
func _halls() -> void:
	var words := ["KAZAMI", "GROUP P", "WARNECK", "ZAGORA"]
	var tints := [Color(1.0, 0.25, 0.62), Color(0.25, 0.92, 1.0), Color(1.0, 0.72, 0.20), Color(0.45, 1.0, 0.45)]
	for k in 4:
		var c := Vector3(box.position.x - 62.0, ground, lerpf(box.position.y + 25.0, box.end.y - 25.0, k / 3.0))
		var t := Transform3D(Basis(Vector3.UP, -PI * 0.5), c)   # -Z zeigt zur Strecke
		if float(tb.nearest(c.x + 14.0, c.z).dist) < hw + rail_at + 9.0:
			continue
		_block(c, 28.0)
		batch.box(t, Vector3(0, 6.0, 0), Vector3(48, 12.0, 24), [Color("4a3a40"), Color("3b4454")][k % 2])
		batch.prism(t, Vector3(0, 14.2, 0), Vector3(49, 4.4, 25), Color("2a2e38"))
		for q in 5:
			batch.box(t, Vector3(-18.0 + q * 9.0, 2.6, -12.06), Vector3(5.6, 5.2, 0.14), LAMP if (q + k) % 3 == 0 else Color("59606d"), (q + k) % 3 == 0)
		for q in 9:
			batch.box(t, Vector3(-20.0 + q * 5.0, 9.6, -12.06), Vector3(3.0, 1.0, 0.12), LAMP if (q * 7 + k) % 5 < 3 else DARK, (q * 7 + k) % 5 < 3)
		_neon(t, words[k], tints[k], 22.0, Vector3(0, 14.4, -12.8))
	# Schrift über der Zielgeraden, zum Wasser hin
	_neon(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(quay - 1.4, ground, 0.0)), "HAFENRING", Color(0.25, 0.92, 1.0), 26.0, Vector3(0, 6.4, 0))


## Leuchtschrift auf dunklem Grund; schaut nach -Z
func _neon(t: Transform3D, text: String, c: Color, width: float, at: Vector3) -> void:
	var img := Image.create(text.length() * 6 + 7, 15, false, Image.FORMAT_RGBA8)
	img.fill(Color("14161d"))
	for x in img.get_width():
		for y: int in [0, 14]:
			img.set_pixel(x, y, c.darkened(0.35))
	tb._paint_text(img, text, 4, 1, c)
	var quad := QuadMesh.new()
	quad.size = Vector2(width, width * 15.0 / img.get_width())
	var m := tb._mat(tb._img_tex(img))
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Neon"
	mi.mesh = quad
	mi.transform = t * Transform3D(Basis(Vector3.UP, PI), at)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tb._gen.add_child(mi)
	batch.box(t, at + Vector3(0, 0, 0.14), Vector3(width + 0.4, quad.size.y + 0.4, 0.2), DARK)
	for s: float in [-0.4, 0.4]:
		batch.box(t, Vector3(at.x + s * width, at.y * 0.5, at.z + 0.2), Vector3(0.3, at.y, 0.3), DARK)
	var o := OmniLight3D.new()
	o.position = t * (at + Vector3(0, 0, -3.0))
	o.light_color = c
	o.light_energy = 3.0
	o.omni_range = 26.0
	o.distance_fade_enabled = true
	o.distance_fade_begin = 160.0
	o.distance_fade_length = 40.0
	tb._gen.add_child(o)


## Hochhäuser mit erleuchteten Fenstern, landeinwärts und auf der anderen Seite des Wassers
func _city() -> void:
	var c := box.get_center()
	for v in 3:
		var img := Image.create(12, 24, false, Image.FORMAT_RGBA8)
		var r := tb._px_rng(240 + v)
		img.fill(Color(0.055, 0.065, 0.13))
		for y in range(1, 24, 2):
			for x in range(1, 12, 2):
				if r.randf() < 0.42:
					img.set_pixel(x, y, [Color(1.0, 0.86, 0.55), Color(0.72, 0.86, 1.0), Color(1.0, 0.70, 0.40)][r.randi() % 3] * r.randf_range(0.55, 1.0))
		var m := tb._mat(tb._img_tex(img))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.uv1_scale = Vector3(3, 2, 1)   # jede Seite des Würfels bekommt das ganze Bild
		m.disable_fog = true
		var mesh := BoxMesh.new()
		mesh.material = m
		var xf: Array[Transform3D] = []
		for k in 34:
			var over := k % 2 == 0   # am anderen Ufer
			var a := rng.randf_range(-1.15, 1.15)
			var far := rng.randf_range(980.0, 1250.0) if over else rng.randf_range(520.0, 800.0)
			var p := Vector3(c.x + cos(a) * far * (1.0 if over else -1.0), 0, c.y + sin(a) * far)
			var size := Vector3(rng.randf_range(24, 46), rng.randf_range(50, 170) * (1.0 - 0.5 * absf(a)), rng.randf_range(24, 46))
			p.y = ground - 4.0 + size.y * 0.5
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * 0.6).scaled_local(size), p))
		tb._multimesh("City%d" % v, mesh, xf)


func _stars() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = Color(0.86, 0.89, 1.0)
	var star := BoxMesh.new()
	star.size = Vector3.ONE * 6.0
	star.material = m
	var xf: Array[Transform3D] = []
	for k in 320:
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.14, 1.4)
		xf.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.35, 1.2)), Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 2900.0))
	tb._multimesh("Stars", star, xf)
	var ball := SphereMesh.new()
	ball.radius = 105.0
	ball.height = 210.0
	ball.radial_segments = 14
	ball.rings = 8
	var gold := m.duplicate() as StandardMaterial3D
	gold.albedo_color = Color(0.98, 0.93, 0.80)
	ball.material = gold
	var moon: Array[Transform3D] = [Transform3D(Basis(), Vector3(0.80, 0.34, -0.50).normalized() * 2700.0)]
	tb._multimesh("Moon", ball, moon)
