extends "res://scripts/track/alps_props.gd"
## Kulissen der Wüste, je Zone (desert.gd): Dünenmeer mit Karawane und Wrack, Canyon mit Felsbogen, Salzsee,
## Oase, Lehmdorf, Steinwüste, Ruinen mit Sphinx, Biwak. Bei freier Fahrt dazu die Tafeln der Wegpunkte.
## Ort wie im Gebirge: x = quer zur Straße, y über der Fahrbahn.

const DesertLife := preload("res://scripts/track/desert_life.gd")
const CLAY := [Color(0.82, 0.60, 0.40), Color(0.76, 0.52, 0.33), Color(0.88, 0.68, 0.47), Color(0.80, 0.56, 0.40)]
const CLOTH := [Color(0.80, 0.15, 0.10), Color(0.15, 0.38, 0.62), Color(0.92, 0.70, 0.14), Color(0.24, 0.52, 0.32)]
const ROBES := [Color(0.93, 0.93, 0.90), Color(0.20, 0.36, 0.60), Color(0.80, 0.30, 0.15), Color(0.93, 0.93, 0.90), Color(0.25, 0.22, 0.24)]
const TENTS := [Color(0.80, 0.15, 0.11), Color(0.90, 0.88, 0.82), Color(0.18, 0.38, 0.60), Color(0.92, 0.68, 0.14), Color(0.26, 0.50, 0.32)]
const RED_STONE := Color(0.62, 0.33, 0.19)
const PALE_STONE := Color(0.80, 0.62, 0.42)
const CAMEL := Color(0.68, 0.48, 0.28)
const POLE := Color(0.30, 0.22, 0.16)

var dark := false
var _glow := false                   ## Lichter an: Nacht, Abend und Sandsturm
var _free_ride := false


func build() -> void:
	dark = tb.condition in ["sternnacht", "nachtsturm"]
	_glow = dark or tb.condition in ["abendrot", "sandsturm"]
	night = dark
	_free_ride = tb.def.has("free")
	_b = Batch.new(tb)
	life = DesertLife.new()
	life.name = "DesertLife"
	life.track = tb
	life.bird = Color(0.13, 0.11, 0.10)
	coast.life = life
	tb._gen.add_child(life)
	_palm_mesh()
	if dark:
		var f := tb.forwards[tb._index_at(150.0)]
		life.add_stars(Vector3(f.x, 0.36, f.z).rotated(Vector3.UP, 0.30))
	if coast.zones.any(func(z: Array) -> bool: return z[2] == "salz") and tb.condition in ["hitze", "abendrot"]:
		life.add_mirage()
	var seen := {}
	for z: Array in coast.zones:
		var a := maxf(float(z[0]), 14.0)
		var b := minf(float(z[1]), tb.finish_dist + 20.0)
		if b - a < 20.0:
			continue
		var first := not seen.has(z[2])
		seen[z[2]] = true
		match z[2]:
			"sandmeer": _sand_sea(a, b, first)
			"canyon": _canyon(a, b)
			"salz": _salt(a, b)
			"oase": _oasis(a, b)
			"lehmdorf": _clay_town(a, b, first)
			"steinfeld": _stones(a, b)
			"ruinen": _ruins(a, b, first)
			"biwak": _camp(a, b)
	if _free_ride:
		for k in tb.def.waypoints.size():
			_waypoint(tb.def.waypoints[k], k + 1)
	_mesas()
	_b.flush()


# --- Kleinteile ---------------------------------------------------------------

func _turned(t: Transform3D, a: float) -> Transform3D:
	return t.rotated_local(Vector3.UP, a)


## Palme als Netz, das wie die Bäume im Wald nachgibt
func _palm_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.42, 6.4, 0)
	for k in 9:
		var a := deg_to_rad(k * 40.0 + (k % 3) * 9.0)
		var out := Vector3(cos(a), 0, sin(a))
		var across := Vector3(-out.z, 0, out.x)
		var prev := top
		var w0 := 0.18
		for e: Array in [[1.2, 0.42, 0.40], [2.5, 0.10, 0.36], [3.5, -0.75, 0.24], [4.1, -1.75, 0.03]]:
			var q := top + out * float(e[0]) + Vector3.UP * float(e[1])
			var w1: float = e[2]
			for v: Array in [[prev - across * w0, 0, 0], [prev + across * w0, 1, 0], [q + across * w1, 1, 1], [prev - across * w0, 0, 0], [q + across * w1, 1, 1], [q - across * w1, 0, 1]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(v[0])
			prev = q
			w0 = w1
	var leaf := tb._mat(tb._tex_noise(8, Color(0.27, 0.49, 0.17), 0.08, 351), true)
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.backlight_enabled = true
	leaf.backlight = Color(0.6, 0.6, 0.6)
	var mesh := st.commit()
	mesh.surface_set_material(0, leaf)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		var c := CylinderMesh.new()
		c.bottom_radius = 0.25 - k * 0.02
		c.top_radius = 0.20 - k * 0.02
		c.height = 1.2
		c.radial_segments = 6
		c.rings = 0
		wood.append_from(c, 0, Transform3D(Basis(Vector3.BACK, -k * 0.045), Vector3(0.017 * k * k, 0.35 + k * 1.08, 0)))
	for k in 5:
		var nut := BoxMesh.new()
		nut.size = Vector3.ONE * 0.26
		wood.append_from(nut, 0, Transform3D(Basis(), top + Vector3(sin(k * 1.3) * 0.3, -0.3, cos(k * 1.3) * 0.3)))
	wood.commit(mesh)
	mesh.surface_set_material(1, tb._mat(tb._tex_noise(16, Color(0.46, 0.33, 0.20), 0.08, 352), true))
	_meshes["palm"] = mesh


func _palm(t: Transform3D, s: float) -> void:
	var p := t.origin - Vector3.UP * 0.25
	var near := float(tb.nearest_any(p.x, p.z).dist) < 26.0
	tb._land._tree("palm", p, s, false, near)
	if near:
		_solid(t, Vector3(0, 2.0, 0), Vector3(0.5, 4.4, 0.5), "Palm")
	else:
		_keep(t)


func _rock(t: Transform3D, s: float, c := RED_STONE) -> void:
	t = _turned(t, rng.randf() * TAU)
	c = c.lightened(rng.randf() * 0.10).darkened(rng.randf() * 0.12)
	_b.tube(t, Vector3(0, s * 0.30, 0), s, s * 0.55, s * 0.95, c, 6, false, Vector3(rng.randf_range(-13, 13), 0, rng.randf_range(-13, 13)))
	_b.tube(t, Vector3(s * 0.55, s * 0.14, s * 0.6), s * 0.5, s * 0.3, s * 0.5, c.lightened(0.08), 5)
	if s > 0.55 and float(tb.nearest_any(t.origin.x, t.origin.z).dist) < 40.0:
		_solid(t, Vector3(0, s * 0.3, 0), Vector3(s * 1.5, s * 1.1, s * 1.5), "Rocks")


func _bush(t: Transform3D) -> void:
	for q in 5:
		_b.box(t, Vector3(sin(q * 1.3) * 0.3, 0.3, cos(q * 1.3) * 0.3), Vector3(0.07, 0.8, 0.07), Color(0.52, 0.46, 0.22), false, Vector3(cos(q * 1.3) * 28.0, 0, -sin(q * 1.3) * 28.0))


func _scatter(a: float, b: float, n: int, near: float, far: float, gap: float, make: Callable) -> void:
	for k in n:
		var t := _at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(near, far))
		if _free(t, Vector2(0.5, 0.5), gap):
			make.call(t)


func _person(t: Transform3D) -> void:
	var c: Color = _pick(ROBES)
	_b.box(t, Vector3(0, 0.45, 0), Vector3(0.46, 0.9, 0.34), c.darkened(0.08))
	_b.box(t, Vector3(0, 1.15, 0), Vector3(0.52, 0.62, 0.36), c)
	for s: float in [-1.0, 1.0]:
		_b.box(t, Vector3(s * 0.34, 1.08, -0.05), Vector3(0.16, 0.66, 0.20), c.darkened(0.12), false, Vector3(0, 0, s * 9.0))
	_b.box(t, Vector3(0, 1.62, 0), Vector3(0.30, 0.32, 0.30), Color(0.62, 0.42, 0.28))
	_b.box(t, Vector3(0, 1.82, 0.02), Vector3(0.38, 0.18, 0.38), _pick(CLOTH))


func _camel(t: Transform3D, load_color := Color(0, 0, 0, 0)) -> void:
	var c := CAMEL.lightened(rng.randf() * 0.08)
	_b.box(t, Vector3(0, 1.75, 0), Vector3(0.85, 0.85, 1.9), c)
	_b.box(t, Vector3(0, 2.35, 0), Vector3(0.6, 0.6, 0.8), c)
	_b.box(t, Vector3(0, 2.05, -1.25), Vector3(0.36, 0.4, 0.9), c, false, Vector3(35, 0, 0))
	_b.box(t, Vector3(0, 2.6, -1.65), Vector3(0.34, 0.95, 0.34), c)
	_b.box(t, Vector3(0, 3.0, -1.95), Vector3(0.36, 0.36, 0.75), c)
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.7, 0.7]:
			_b.box(t, Vector3(s * 0.28, 0.68, z), Vector3(0.18, 1.4, 0.18), c.darkened(0.12))
	if load_color.a > 0.0:
		_b.box(t, Vector3(0, 2.25, 0.1), Vector3(1.15, 0.5, 1.3), load_color)
		for s: float in [-1.0, 1.0]:
			_b.box(t, Vector3(s * 0.62, 1.8, 0.1), Vector3(0.35, 0.7, 0.9), load_color.darkened(0.25))
	_keep(t)


## Rot-weiße Tonne, im Sturm mit Fähnchen
func _barrel(t: Transform3D, flag := false) -> void:
	_b.tube(t, Vector3(0, 0.5, 0), 0.34, 0.34, 1.0, RED, 9)
	_b.tube(t, Vector3(0, 0.55, 0), 0.36, 0.36, 0.22, WHITE, 9)
	if flag:
		_b.box(t, Vector3(0, 1.8, 0), Vector3(0.07, 1.8, 0.07), DARK)
		_b.box(t, Vector3(0.4, 2.4, 0), Vector3(0.8, 0.5, 0.05), YELLOW)


## Tonnen links und rechts, damit man die Spur auch im Sturm findet
func _barrels(a: float, b: float, step: float, lat := 6.3) -> void:
	if _free_ride:
		return
	var flag: bool = tb.condition in ["sandsturm", "nachtsturm"]
	var d := a + step * 0.5
	while d < b:
		for side: float in [-1.0, 1.0]:
			var t := _at(d, side * lat)
			if _free(t, Vector2(0.1, 0.1), 0.5):
				_barrel(t, flag)
		d += step


func _wreck(t: Transform3D) -> void:
	var c := Color(0.50, 0.28, 0.16)
	_b.box(t, Vector3(0, 0.6, 0), Vector3(1.7, 0.7, 4.0), c)
	_b.box(t, Vector3(0, 1.3, 0.2), Vector3(1.5, 0.12, 1.7), c.lightened(0.08))
	for s: float in [-1.0, 1.0]:
		for z: float in [-0.5, 1.0]:
			_b.box(t, Vector3(s * 0.7, 1.0, z), Vector3(0.08, 0.7, 0.08), c)
		_b.tube(t, Vector3(s * 0.8, 0.25, -1.3), 0.32, 0.32, 0.2, DARK, 8, false, Vector3(0, 0, 90))
	_solid(t, Vector3(0, 0.7, 0), Vector3(1.8, 1.4, 4.0), "Wreck")


## Flugzeug, halb im Sand versunken
func _plane(t: Transform3D) -> void:
	var al := Color(0.78, 0.80, 0.82)
	t = t.translated_local(Vector3(0, -1.2, 0))
	_b.tube(t, Vector3(0, 1.2, 0), 1.7, 1.7, 11.0, al, 10, false, Vector3(82, 0, 0))
	_b.tube(t, Vector3(0, 0.4, -7.0), 1.7, 0.5, 3.2, al.darkened(0.08), 10, false, Vector3(-98, 0, 0))
	_b.box(t, Vector3(3.8, 1.6, -0.5), Vector3(8.5, 0.28, 2.6), al, false, Vector3(0, 12, 9))
	_b.box(t, Vector3(0, 4.4, 5.3), Vector3(0.28, 3.8, 2.2), RED, false, Vector3(-12, 0, 0))
	_b.box(t, Vector3(0, 2.9, 5.6), Vector3(5.6, 0.2, 1.5), al)
	for k in 5:
		_b.box(t, Vector3(1.55, 1.7, -3.0 + k * 1.5), Vector3(0.2, 0.5, 0.6), DARK)
	_solid(t, Vector3(0, 1.4, -0.6), Vector3(3.6, 3.4, 14.0), "Plane")


func _tent(t: Transform3D, c: Color, w := 5.0, l := 6.0, lit := false) -> void:
	_b.prism(t, Vector3(0, 1.7, 0), Vector3(w, 3.4, l), c)
	for z: float in [-1.0, 1.0]:
		var e := l * 0.5 + 0.03
		if lit:
			_b.box(t, Vector3(0, 0.9, z * e), Vector3(w * 0.26, 1.8, 0.06), Color(1.0, 0.72, 0.35), true)
		else:
			_b.prism(t, Vector3(0, 1.0, z * e), Vector3(w * 0.42, 2.0, 0.06), c.darkened(0.55))
	if lit:
		_light(t * Vector3(0, 1.4, -l * 0.5 - 1.6), Color(1.0, 0.66, 0.32), 2.0, 9.0)
	_solid(t, Vector3(0, 1.2, 0), Vector3(w * 0.75, 2.4, l), "Tent")


## Begleit-Lkw der Rallye
func _lorry(t: Transform3D, c: Color) -> void:
	_b.box(t, Vector3(0, 2.3, 0.9), Vector3(2.7, 2.7, 5.2), c)
	_b.box(t, Vector3(0, 2.4, 0.9), Vector3(2.74, 0.5, 5.0), WHITE)
	_b.box(t, Vector3(0, 2.0, -2.9), Vector3(2.6, 2.3, 2.0), c.lightened(0.1))
	_b.box(t, Vector3(0, 2.5, -3.92), Vector3(2.3, 0.9, 0.06), DARK)
	_b.box(t, Vector3(0, 1.0, -3.95), Vector3(2.7, 0.5, 0.2), DARK)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.7, 0.4, 2.3]:
			_b.tube(t, Vector3(s * 1.25, 0.8, z), 0.85, 0.85, 0.6, DARK, 10, false, Vector3(0, 0, 90))
		_b.box(t, Vector3(s * 0.9, 1.35, -3.97), Vector3(0.4, 0.3, 0.1), Color(1.0, 0.95, 0.75), true)
	_solid(t, Vector3(0, 1.9, -0.2), Vector3(2.8, 3.8, 7.6), "Truck")


func _fire(t: Transform3D, people := 5) -> void:
	for k in 7:
		_b.box(t, Vector3(sin(k * 0.9) * 0.8, 0.15, cos(k * 0.9) * 0.8), Vector3.ONE * 0.4, Color(0.35, 0.28, 0.24))
	life.add_fire(t.origin, 5.5 if dark else 0.0)
	life.add_steam(t * Vector3(0, 1.8, 0), Color(0.42, 0.38, 0.38), 0.30, 9.0, 6, Vector3(0.5, 1.0, 0.1), 160.0)
	for k in people:
		var p := t.translated_local(Vector3(sin(k * 1.25) * 2.3, 0, cos(k * 1.25) * 2.3))
		if _free(p, Vector2(0.3, 0.3), 1.4):
			_person(p)
	_keep(t)


## Lichterkette quer über die Spur
func _string(d: float, high := 5.4, half := 9.0) -> void:
	if absf(tb.curvature[tb._index_at(d)]) > 0.02:
		return
	var p0 := _p(d, -half, high)
	var p1 := _p(d, half, high)
	for q in 17:
		var f := q / 16.0
		_b.box(Transform3D(Basis(), p0.lerp(p1, f) - Vector3.UP * 1.4 * sin(PI * f)), Vector3.ZERO, Vector3.ONE * 0.24, Color(1.0, 0.82, 0.45) if q % 3 else Color(1.0, 0.45, 0.20), _glow)
	for e: Vector3 in [p0, p1]:
		_b.box(Transform3D(Basis(), e), Vector3(0, -high * 0.5, 0), Vector3(0.16, high + 0.6, 0.16), POLE)
		_solid(Transform3D(Basis(), e), Vector3(0, -high * 0.5, 0), Vector3(0.3, high, 0.3), "Masts")
	if dark:
		_light(p0.lerp(p1, 0.5) - Vector3.UP * 0.8, Color(1.0, 0.76, 0.46), 2.2, 14.0)


## Tafel mit der Nummer; die beiden hohen Fahnen baut track_builder.gd als Tor
func _waypoint(d: float, n: int) -> void:
	for side: float in [-1.0, 1.0]:
		var t := _at(d, side * 16.6)
		_b.box(t, Vector3(0, 1.6, 0), Vector3(0.18, 4.4, 0.18), DARK)
		_barrel(_at(d + 6.0, side * 15.5))
		_barrel(_at(d - 6.0, side * 15.5))
		_keep(t)
		var img := Image.create(40, 18, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.05, 0.05, 0.07))
		tb._paint_text(img, "WP %d" % n, 5, 1, Color(1.0, 0.8, 0.1))
		var root := Node3D.new()
		root.transform = Transform3D(tb.transform_at(d).basis, t.origin)
		tb._gen.add_child(root)
		tb._gate_panel(root, img, 5.2, Vector3(0, 3.9, 0), 0.12)
	if dark:
		_light(_p(d, 0.0, 6.0), Color(1.0, 0.82, 0.5), 3.0, 26.0)


# --- Zonen --------------------------------------------------------------------

## Dünen: Karawane auf dem Kamm, Wracks, Staubteufel, Geier
func _sand_sea(a: float, b: float, first: bool) -> void:
	_barrels(a, b, 34.0 if tb.condition in ["sandsturm", "nachtsturm"] else 62.0)
	_scatter(a, b, int((b - a) / 14.0), 8.0, 46.0, 2.0, _bush)
	var d := a + rng.randf_range(120.0, 220.0)
	while d < b - 90.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		for q in rng.randi_range(5, 8):
			var t := _at(d + q * 6.6, side * (22.0 + q * 1.8))
			if _free(t, Vector2(1.0, 1.6), 5.0):
				_camel(_turned(t, rng.randf_range(-0.12, 0.12)), CLOTH[q % 4])
				if q == 0:
					_person(t.translated_local(Vector3(0.8, 0, -3.4)))
		d += rng.randf_range(420.0, 680.0)
	if first and b - a > 500.0:
		var t := _turned(_at(lerpf(a, b, 0.42), (1.0 if rng.randf() < 0.5 else -1.0) * 21.0), 2.3)
		if _free(t, Vector2(8.0, 9.0), 3.0):
			_plane(t)
	for k in int((b - a) / 500.0) + 1:
		var t := _turned(_at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(13.0, 24.0)), rng.randf() * TAU)
		if _free(t, Vector2(2.4, 2.4), 4.0) and tb._no_neighbor(t.origin, 5.0):
			_wreck(t.translated_local(Vector3(0, -0.35, 0)))
	_wild(a, b)


func _wild(a: float, b: float) -> void:
	var d := a + rng.randf_range(60.0, 160.0)
	while d < b:
		if rng.randf() < 0.6 and not dark:
			life.add_devil(_at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(45.0, 90.0)).origin, rng.randf_range(6.0, 16.0))
		else:
			life.add_gulls(d, rng.randf_range(-30.0, 30.0), rng.randf_range(16.0, 26.0), 4)
		d += rng.randf_range(260.0, 420.0)


## Schlucht: Felsbögen über der Straße, Brocken am Fuß, Felsnadeln
func _canyon(a: float, b: float) -> void:
	_scatter(a, b, int((b - a) / 5.0), 7.5, 9.6, 1.4, func(t: Transform3D) -> void: _rock(t, rng.randf_range(0.35, 1.4)))
	_scatter(a, b, int((b - a) / 12.0), 6.9, 9.0, 0.8, _bush)
	var d := a + rng.randf_range(70.0, 130.0)
	while d < b - 40.0:
		var i := tb._index_at(d)
		if absf(tb.curvature[i]) < 0.009:
			_rock_arch(d)
			d += rng.randf_range(260.0, 420.0)
		else:
			d += 9.0
	d = a + rng.randf_range(30.0, 60.0)
	while d < b - 20.0:
		var t := _at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(12.5, 15.0))
		if _free(t, Vector2(2.0, 2.0), 3.2):
			_needle(t.translated_local(Vector3(0, -1.0, 0)), rng.randf_range(6.0, 11.0))
		d += rng.randf_range(60.0, 130.0)
	d = a + 90.0
	while d < b:
		life.add_gulls(d, 0.0, 32.0, 3)
		d += 380.0


func _rock_arch(d: float) -> void:
	for q in 15:
		var a := PI * q / 14.0
		var i := tb._index_at(d)
		var f := Vector3(tb.forwards[i].x, 0, tb.forwards[i].z).normalized()
		var t := Transform3D(Basis.looking_at(f, Vector3.UP), _p(d, -cos(a) * 12.0 * _s, sin(a) * 12.5 - 1.2))
		var c := Color(0.70, 0.37, 0.21) if q % 2 else Color(0.58, 0.28, 0.15)
		_b.box(t, Vector3.ZERO, Vector3(4.4 + (q * 5) % 3, 3.4, 8.0 + (q * 3) % 4), c, false, Vector3(0, q * 7.0, -rad_to_deg(a)))
	for s: float in [-1.0, 1.0]:
		_solid(_at(d, s * 12.0), Vector3(0, 2.0, 0), Vector3(4.6, 6.0, 9.0), "RockArch")


func _needle(t: Transform3D, h: float) -> void:
	for j in 4:
		_b.tube(t, Vector3(0, h * (0.14 + 0.25 * j), 0), h * (0.22 - j * 0.032), h * (0.20 - j * 0.036), h * 0.26, Color(0.62, 0.30, 0.16) if j % 2 else Color(0.78, 0.44, 0.25), 7, false, Vector3(0, j * 30.0, 0))
	_b.tube(t, Vector3(0, h * 1.06, 0), h * 0.12, h * 0.15, h * 0.12, Color(0.66, 0.34, 0.19), 7)
	_solid(t, Vector3(0, h * 0.4, 0), Vector3(h * 0.34, h * 0.9, h * 0.34), "Needle")


## Salzsee: Risse in Sechsecken, Tonnen, verrostete Autos, Salzhaufen
func _salt(a: float, b: float) -> void:
	_barrels(a, b, 26.0)
	var d := a
	while d < b:
		var i := tb._index_at(d)
		if absf(tb.curvature[i]) < 0.03:
			for k in range(-9, 10):
				if absi(k) < 2:
					continue
				var c := _p(d + (k % 2) * 2.4, k * 5.2, 0.0)
				var q := tb.nearest(c.x, c.z)
				if float(q.dist) < 6.2 or float(coast.get_v("pale", q.along)) < 0.8:
					continue
				for e in 3:
					var turn := PI / 3.0 * e + 0.5 + sin(c.x * 0.7 + c.z) * 0.25
					var p0 := c + Vector3(cos(turn), 0, sin(turn)) * 3.0
					var p1 := c + Vector3(cos(turn + PI / 3.0), 0, sin(turn + PI / 3.0)) * 3.0
					var o := (p1 - p0).cross(Vector3.UP).normalized() * 0.09
					_quad(p0 - o + Vector3.UP * 0.02, p0 + o + Vector3.UP * 0.02, p1 + o + Vector3.UP * 0.02, p1 - o + Vector3.UP * 0.02, Vector3.UP, Color(0.74, 0.69, 0.67))
		d += 4.6
	d = a + rng.randf_range(60.0, 140.0)
	while d < b - 40.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := _turned(_at(d, side * rng.randf_range(12.0, 26.0)), rng.randf() * TAU)
		if _free(t, Vector2(2.4, 2.4), 3.5):
			if rng.randf() < 0.5:
				_wreck(t)
			else:
				for k in 5:   # aufgeschüttetes Salz zum Trocknen
					var e := t.translated_local(Vector3((k % 3) * 3.2 - 3.0, 0, k / 3 * 3.0))
					if _free(e, Vector2(1.2, 1.2), 3.0):
						_b.tube(e, Vector3(0, 0.6, 0), 1.3, 0.1, 1.3, Color(0.97, 0.96, 0.95), 8)
				_keep(t)
		d += rng.randf_range(150.0, 260.0)
	if not dark:
		for k in int((b - a) / 500.0) + 1:
			life.add_devil(_at(rng.randf_range(a, b), (1.0 if k % 2 else -1.0) * rng.randf_range(50.0, 110.0)).origin, 20.0)


## Oase: dichte Palmen, ein Teich, Zelte und trinkende Kamele
func _oasis(a: float, b: float) -> void:
	_scatter(a, b, int((b - a) / 3.4), 7.6, 44.0, 2.0, func(t: Transform3D) -> void:
		if tb._no_neighbor(t.origin, 2.6):
			_palm(t, rng.randf_range(0.8, 1.35)))
	var d := a + rng.randf_range(40.0, 80.0)
	while d < b - 40.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var r := rng.randf_range(7.0, 10.0)
		var t := _at(d, side * (r + rng.randf_range(12.0, 18.0)))
		if _free(t, Vector2(r * 1.2, r * 1.2), 3.0):
			_pond(t, r)
			for k in rng.randi_range(2, 4):
				var e := t.rotated_local(Vector3.UP, k * 1.1 + 0.4).translated_local(Vector3(0, 0, r + 1.8))
				e.origin.y = tb.terrain_height_at(e.origin.x, e.origin.z)
				if _free(e, Vector2(1.0, 1.6), 3.0):
					_camel(e, CLOTH[k % 4] if k % 2 else Color(0, 0, 0, 0))
		d += rng.randf_range(150.0, 260.0)
	d = a + 25.0
	while d < b - 20.0:
		var t := _turned(_at(d, (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(13.0, 18.0)), PI * 0.5 + rng.randf_range(-0.4, 0.4))
		if _free(t, Vector2(3.2, 3.2), 2.5) and tb._no_neighbor(t.origin, 4.5):
			_tent(t, _pick([Color(0.90, 0.88, 0.82), Color(0.28, 0.22, 0.20), Color(0.72, 0.30, 0.18)]), 5.0, 6.0, _glow and rng.randf() < 0.6)
		d += rng.randf_range(60.0, 110.0)
	_barrels(a, b, 80.0)


func _pond(t: Transform3D, r: float) -> void:
	var y := 0.0
	for k in 8:   # auf den höchsten Punkt des Ufers, sonst schaut der Sand heraus
		var e := t * (Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * r)
		y = maxf(y, tb.terrain_height_at(e.x, e.z) - t.origin.y)
	t = t.translated_local(Vector3(0, y, 0))
	_b.tube(t, Vector3(0, -0.45, 0), r * 1.25, r * 1.08, 1.1, Color(0.42, 0.50, 0.22), 14)
	_b.tube(t, Vector3(0, -0.42, 0), r * 1.02, r * 1.02, 1.1, Color(0.16, 0.42, 0.46), 14)
	_b.tube(t, Vector3(0, -0.41, 0), r * 0.62, r * 0.62, 1.1, Color(0.10, 0.32, 0.42), 12)
	for k in 14:
		var a := rng.randf() * TAU
		var e := Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(1.0, 1.14)
		_b.box(t, e + Vector3(0, 0.7, 0), Vector3(0.10, 1.4, 0.10), Color(0.34, 0.52, 0.20), false, Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9)))
	_solid(t, Vector3(0, -0.2, 0), Vector3(r * 1.7, 1.0, r * 1.7), "Pond")


## Dorf aus Lehm: flache Häuser dicht an der Straße, Marktstände, Leute, ein Turm
func _clay_town(a: float, b: float, first: bool) -> void:
	var d := a + 6.0
	var k := rng.randi_range(0, 6)
	while d < b - 6.0:
		for side: float in [-1.0, 1.0]:
			var l := rng.randf_range(7.5, 11.0)
			var t := _at(d + side * 3.5, side * rng.randf_range(12.6, 15.0))
			if _free(t, Vector2(4.6, l * 0.5 + 0.8), 1.8) and tb._no_neighbor(t.origin, 6.0):
				_clay_house(t, rng.randf_range(6.5, 8.5), 3.0 + (k % 3) * 1.5, l, CLAY[k % 4], k % 7 == 3)
			k += 1
		d += rng.randf_range(15.5, 19.0)
	d = a + 14.0
	while d < b - 8.0:
		var side := 1.0 if k % 2 else -1.0
		var t := _at(d, side * 8.7)
		if _free(t, Vector2(1.4, 1.8), 0.9) and tb._no_neighbor(t.origin, 3.0):
			_stall(t, side, CLOTH[k % 4])
		k += 1
		d += rng.randf_range(15.0, 24.0)
	for q in int((b - a) / 9.0):
		var t := _at(rng.randf_range(a, b), (1.0 if q % 2 else -1.0) * rng.randf_range(6.6, 8.0))
		if _free(t, Vector2(0.3, 0.3), 1.4) and tb._no_neighbor(t.origin, 0.9):
			_person(t)
	_scatter(a, b, int((b - a) / 14.0), 8.0, 30.0, 2.4, func(t: Transform3D) -> void:
		if tb._no_neighbor(t.origin, 3.4):
			_palm(t, rng.randf_range(0.8, 1.2)))
	d = a + 20.0
	while d < b - 10.0:
		_string(d)
		d += rng.randf_range(34.0, 48.0)
	if first:
		var t := _at(lerpf(a, b, 0.5), (1.0 if rng.randf() < 0.5 else -1.0) * 23.0)
		if _free(t, Vector2(3.0, 3.0), 6.0):
			_tower(t)


func _clay_house(t: Transform3D, w: float, h: float, l: float, c: Color, dome: bool) -> void:
	_b.box(t, Vector3(0, h * 0.5 - 0.5, 0), Vector3(w, h + 1.0, l), c)
	_b.box(t, Vector3(0, h + 0.25, 0), Vector3(w + 0.3, 0.5, l + 0.3), c.lightened(0.06))
	_b.box(t, Vector3(0, h + 0.40, 0), Vector3(w - 0.6, 0.5, l - 0.6), c.darkened(0.25))
	for q in int(l / 1.6):   # Balkenköpfe unter dem Dach
		for s: float in [-1.0, 1.0]:
			_b.box(t, Vector3(s * (w * 0.5 + 0.3), h - 0.5, -l * 0.5 + 0.8 + q * 1.6), Vector3(0.7, 0.18, 0.18), POLE)
	for s: float in [-1.0, 1.0]:
		var fx := s * (w * 0.5 + 0.03)
		_b.box(t, Vector3(fx, 1.05, 0), Vector3(0.1, 2.1, 1.1), Color(0.16, 0.42, 0.55))
		for z: float in [-l * 0.3, l * 0.3]:
			_b.box(t, Vector3(fx, 2.0, z), Vector3(0.1, 0.8, 0.6), LAMP if _glow else DARK, _glow)
	if dome:
		var r := w * 0.36
		for e: Array in [[0.0, 1.0, 0.87, 0.5], [0.5, 0.87, 0.5, 0.37], [0.87, 0.5, 0.0, 0.13]]:
			_b.tube(t, Vector3(0, h + 0.5 + r * (float(e[0]) + float(e[3]) * 0.5), 0), r * float(e[1]), r * float(e[2]), r * float(e[3]), Color(0.94, 0.92, 0.86), 10)
	_solid(t, Vector3(0, h * 0.5, 0), Vector3(w + 0.2, h + 1.2, l + 0.2), "ClayHouse")


func _stall(t: Transform3D, side: float, c: Color) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.4, 1.4]:
			_b.box(t, Vector3(x, 1.2, z), Vector3(0.1, 2.4, 0.1), POLE)
	for q in 5:
		_b.box(t, Vector3(0, 2.5, -1.4 + q * 0.7), Vector3(2.6, 0.08, 0.7), c if q % 2 == 0 else WHITE, false, Vector3(0, 0, side * 8.0))
	_b.box(t, Vector3(0, 0.6, 0), Vector3(1.4, 0.9, 2.4), WOOD)
	for q in 6:
		_b.box(t, Vector3(-0.4 + (q % 2) * 0.8, 1.15, -0.9 + (q / 2) * 0.9), Vector3(0.5, 0.3, 0.6), [Color(0.9, 0.5, 0.1), Color(0.75, 0.15, 0.1), Color(0.3, 0.55, 0.2)][q % 3])
	_solid(t, Vector3(0, 1.0, 0), Vector3(2.0, 2.2, 2.8), "Stall")


func _tower(t: Transform3D) -> void:
	_b.box(t, Vector3(0, 8.0, 0), Vector3(4, 18, 4), Color(0.86, 0.66, 0.46))
	_b.box(t, Vector3(0, 17.3, 0), Vector3(5, 0.6, 5), Color(0.70, 0.48, 0.32))
	_b.box(t, Vector3(0, 19.0, 0), Vector3(2.6, 3.4, 2.6), Color(0.90, 0.72, 0.52))
	_b.tube(t, Vector3(0, 21.6, 0), 1.7, 0.0, 2.2, Color(0.20, 0.48, 0.50), 8)
	for s: float in [-1.0, 1.0]:
		for y: float in [5.0, 10.0, 15.0]:
			_b.box(t, Vector3(s * 2.03, y, 0), Vector3(0.1, 1.4, 0.6), LAMP if _glow else DARK, _glow)
	_solid(t, Vector3(0, 6.0, 0), Vector3(4.2, 14.0, 4.2), "ClayHouse")


## Steinwüste: Brocken, Büsche, Steinmännchen, manchmal ein Wrack
func _stones(a: float, b: float) -> void:
	_barrels(a, b, 34.0 if tb.condition in ["sandsturm", "nachtsturm"] else 70.0)
	_scatter(a, b, int((b - a) / 5.5), 8.2, 60.0, 2.2, func(t: Transform3D) -> void:
		var s := 0.35 + 1.7 * pow(rng.randf(), 2.4)
		if _free(t, Vector2(s, s), 1.8) and tb._no_neighbor(t.origin, 1.2 + s):
			_rock(t, s, RED_STONE.lerp(PALE_STONE, rng.randf() * 0.6)))
	_scatter(a, b, int((b - a) / 9.0), 7.0, 40.0, 1.4, _bush)
	var d := a + rng.randf_range(40.0, 90.0)
	while d < b - 20.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := _at(d, side * rng.randf_range(9.0, 14.0))
		if _free(t, Vector2(2.4, 2.4), 2.5) and tb._no_neighbor(t.origin, 4.0):
			if rng.randf() < 0.35:
				_wreck(_turned(t, rng.randf() * TAU))
			elif rng.randf() < 0.6:
				for y in 5:
					_b.box(t, Vector3(rng.randf_range(-0.1, 0.1), 0.22 + y * 0.36, 0), Vector3(1.2 - y * 0.18, 0.38, 1.1 - y * 0.16), RED_STONE.lightened(rng.randf() * 0.2), false, Vector3(0, y * 33.0, 0))
				_solid(t, Vector3(0, 0.9, 0), Vector3(1.2, 1.9, 1.2), "Rocks")
			else:
				_needle(t.translated_local(Vector3(0, -0.6, 0)), rng.randf_range(4.0, 7.0))
		d += rng.randf_range(80.0, 170.0)
	_wild(a, b)


## Versunkene Stadt: Säulenreihen, Mauern, ein Tor, einmal die Sphinx, dahinter Pyramiden
func _ruins(a: float, b: float, first: bool) -> void:
	_barrels(a, b, 30.0)
	var d := a + 16.0
	while d < b - 12.0:
		for k in rng.randi_range(4, 7):   # Säulen links und rechts, manche umgefallen
			for side: float in [-1.0, 1.0]:
				var t := _at(d + k * 10.0, side * 11.0)
				if d + k * 10.0 < b - 8.0 and _free(t, Vector2(1.4, 1.4), 2.4) and tb._no_neighbor(t.origin, 3.5):
					_column(t.translated_local(Vector3(0, -0.4, 0)), [8.0, 5.0, 8.0, 3.2, 6.5, 8.0, 0.0][rng.randi_range(0, 6)])
		d += rng.randf_range(95.0, 150.0)
	d = a + rng.randf_range(20.0, 60.0)
	while d < b - 20.0:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var t := _at(d, side * rng.randf_range(16.0, 24.0))
		if _free(t, Vector2(2.0, 6.0), 4.0) and tb._no_neighbor(t.origin, 6.0):
			for k in 6:   # Mauer, oben abgebrochen
				var h := rng.randf_range(1.2, 4.5)
				_b.box(t, Vector3(0, h * 0.5 - 0.6, -5.0 + k * 2.0), Vector3(1.4, h + 1.0, 2.04), PALE_STONE.darkened(rng.randf() * 0.12))
			_solid(t, Vector3(0, 1.2, 0), Vector3(1.6, 3.4, 12.0), "RuinWall")
		d += rng.randf_range(55.0, 100.0)
	if first:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var at := lerpf(a, b, 0.45)
		for s: float in [side, -side]:   # schaut dem Fahrer entgegen
			var t := _turned(_at(at, s * 34.0), (s * _s) * 2.3 + (PI if _s < 0.0 else 0.0))
			if _free(t, Vector2(13.0, 13.0), 4.0):
				_sphinx(t.scaled_local(Vector3.ONE * 1.8))
				break
		_pyramids(at - 260.0)
	_scatter(a, b, int((b - a) / 10.0), 8.2, 34.0, 2.2, func(t: Transform3D) -> void: _rock(t, rng.randf_range(0.3, 0.9), PALE_STONE))


## high = 0: liegt am Boden
func _column(t: Transform3D, high: float) -> void:
	var c := PALE_STONE.lightened(rng.randf() * 0.08)
	_b.box(t, Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 2.4), c)
	if high <= 0.0:
		for j in 4:
			_b.tube(t, Vector3(1.9, 0.9, -2.0 + j * 1.35), 0.8, 0.8, 1.25, c, 10, false, Vector3(90, 0, 0))
		_solid(t, Vector3(1.0, 0.8, 0), Vector3(3.4, 1.8, 5.4), "Column")
		return
	for j in int(high / 1.3):
		_b.tube(t, Vector3(0, 1.65 + j * 1.3, 0), 0.86, 0.82, 1.3, c.darkened(0.07 * float(j % 2)), 10)
	if high >= 8.0:
		_b.box(t, Vector3(0, 9.0, 0), Vector3(2.6, 0.9, 2.6), c.lightened(0.06))
	_solid(t, Vector3(0, high * 0.5, 0), Vector3(1.9, high + 1.0, 1.9), "Column")


func _sphinx(t: Transform3D) -> void:
	var c := Color(0.80, 0.60, 0.40)
	t = t.translated_local(Vector3(0, -0.8, 0))
	_b.box(t, Vector3(0, 1.8, 5.0), Vector3(5.0, 4.4, 11.0), c.darkened(0.06))           # Leib
	for s: float in [-1.0, 1.0]:
		_b.box(t, Vector3(s * 1.7, 0.8, -4.2), Vector3(1.4, 1.8, 7.0), c)                  # Pranken
		_b.box(t, Vector3(s * 2.6, 6.0, 0.2), Vector3(1.1, 4.8, 2.8), c.lightened(0.05))   # Kopftuch
		_b.box(t, Vector3(s * 0.95, 7.2, -1.98), Vector3(0.9, 0.4, 0.1), Color(0.35, 0.22, 0.14))
	_b.box(t, Vector3(0, 6.4, -0.2), Vector3(4.2, 4.6, 3.5), c)
	_b.box(t, Vector3(0, 8.9, 0.1), Vector3(5.8, 1.3, 3.7), c.lightened(0.05))
	_b.box(t, Vector3(0, 6.2, -2.2), Vector3(0.7, 1.1, 0.6), c.darkened(0.05))
	_b.box(t, Vector3(0, 5.1, -1.98), Vector3(1.7, 0.25, 0.1), Color(0.35, 0.22, 0.14))
	_solid(Transform3D(t.basis.orthonormalized(), t.origin), Vector3(0, 5.0, 2.7), Vector3(10.0, 13.0, 32.0), "Sphinx")


## Mitte einer Kulisse in der Ferne: dort, wo am meisten Platz zur Strecke ist, möglichst vor dem Fahrer
func _far_spot(d: float, reach: float, least: float) -> Variant:
	var i := tb._index_at(d)
	var best: Variant = null
	var room := least
	for k in 16:
		var a := TAU * k / 16.0
		var c := tb._point_at(d) + Vector3(cos(a), 0, sin(a)) * reach
		var gap := INF
		for q in range(0, tb.points.size(), 40):
			gap = minf(gap, Vector2(tb.points[q].x - c.x, tb.points[q].z - c.z).length())
		gap *= 0.55 + 0.45 * (0.5 + 0.5 * Vector3(cos(a), 0, sin(a)).dot(tb.forwards[i]))
		c.y = _ground(c)
		gap -= maxf(c.y - tb._point_at(d).y - 6.0, 0.0) * 4.0   # nicht oben auf einem Berg
		if gap > room:
			room = gap
			best = c
	return best


func _pyramids(d: float) -> void:
	var at: Variant = _far_spot(maxf(d, 100.0), 380.0, 170.0)
	if at == null:
		return
	for e: Array in [[Vector3.ZERO, 120.0, 76.0], [Vector3(130, 0, 60), 92.0, 58.0], [Vector3(-95, 0, 110), 66.0, 42.0]]:
		var p: Vector3 = at + e[0]
		p.y = minf(_ground(p), at.y) - 8.0
		for j in 9:   # Stufen
			var f := j / 9.0
			_b.box(Transform3D(Basis(Vector3.UP, 0.6), p), Vector3(0, float(e[2]) * (f + 0.5 / 9.0), 0), Vector3(float(e[1]) * (1.0 - f), float(e[2]) / 9.0, float(e[1]) * (1.0 - f)), PALE_STONE.darkened(0.05 * float(j % 2)))


## Tafelberge am Horizont
func _mesas() -> void:
	for k in 7:
		var d := tb.total_length * (k + rng.randf_range(0.1, 0.9)) / 7.0
		var at: Variant = _far_spot(d, rng.randf_range(520.0, 760.0), 330.0)
		if at == null:
			continue
		var p: Vector3 = at
		p.y -= 12.0
		var r := rng.randf_range(60.0, 120.0)
		var h := rng.randf_range(50.0, 105.0)
		var t := _turned(Transform3D(Basis(), p), rng.randf() * TAU)
		_b.tube(t, Vector3(0, h * 0.18, 0), r * 1.9, r * 1.08, h * 0.45, Color(0.72, 0.42, 0.24), 11)
		for j in 5:
			_b.tube(t, Vector3(0, h * (0.45 + j * 0.115), 0), r * (1.04 - j * 0.02), r * (1.0 - j * 0.02), h * 0.12, RED_STONE.lightened(0.12) if j % 2 else RED_STONE.darkened(0.12), 11, false, Vector3(0, j * 9.0, 0))
		tb._reserved.append(p)


## Biwak der Rallye: Zelte, Lkw, Lagerfeuer, Lichterketten
func _camp(a: float, b: float) -> void:
	var d := a + 6.0
	var k := rng.randi_range(0, 4)
	while d < b - 6.0:
		for side: float in [-1.0, 1.0]:
			for row in 2:
				var t := _turned(_at(d + row * 5.0, side * (13.5 + row * 9.0 + (k * 5) % 4)), PI * 0.5 + rng.randf_range(-0.3, 0.3))
				k += 1
				if _free(t, Vector2(3.4, 3.4), 2.6) and tb._no_neighbor(t.origin, 5.2):
					if k % 6 == 0:
						_lorry(_turned(t, PI * 0.5), TENTS[k % 5])
					elif k % 6 == 3 and row == 0:
						_fire(t)
					else:
						_tent(t, TENTS[k % 5], 5.0, 6.0, _glow and k % 3 != 0)
		d += rng.randf_range(13.0, 17.0)
	d = a + 12.0
	while d < b - 8.0:
		_string(d)
		d += rng.randf_range(26.0, 36.0)
	for q in int((b - a) / 16.0):
		var t := _at(rng.randf_range(a, b), (1.0 if q % 2 else -1.0) * rng.randf_range(7.0, 9.0))
		if _free(t, Vector2(0.3, 0.3), 1.5) and tb._no_neighbor(t.origin, 0.9):
			_person(t)
	var t := _turned(_at(lerpf(a, b, 0.6), 9.6), 1.0)
	if _free(t, Vector2(1.0, 1.8), 1.6) and tb._no_neighbor(t.origin, 2.4):
		_camel(t)
