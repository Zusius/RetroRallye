extends RefCounted
## Anbauteile der Garage (scenes/car/<auto>_extras.scn): Lackdesigns, Flügel, Lampen, Dach, Felgen.
## Wird von allen Bauskripten nach dem Auto gebaut (build_form.gd bringt eigene Maße mit). scripts/car/car_look.gd holt sich
## daraus die Teile, die gerade gebraucht werden. Namen: D_<Design>_…, W_<Flügel>_…, L_<Lampen>_…,
## R_<Dach>_…, F_<Felge>, B_<Felge> (dunkle Rückseite); "…_lampN" geht mit PodLampN zusammen kaputt.
## Farben red, yellow und rim färbt car_look.gd um, die übrigen bleiben.

const FIXED := {"xweiss": "f4f4ee", "xschwarz": "1a1a20", "xrot": "e02020", "xgelb": "ffc81e", "xblau": "1747b8",
	"xorange": "ff7a1c", "xpink": "ff5aa8", "xdunkel": "1c3f28", "xhell": "8fae5a"}

var b: Object            ## build_falke.gd, build_wiesel.gd oder eines auf build_form.gd
var wiesel: bool
var form: bool
var zf: float            ## Dach vorn
var zr: float            ## und hinten
var y: float             ## Dachhöhe


func build(builder: Object, small: bool) -> void:
	b = builder
	wiesel = small
	form = "PODS" in b
	zf = b.CAB_FRONT[1]
	zr = b.CAB_REAR[1]
	y = b.CAB_Y[1]
	for k: String in FIXED:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(FIXED[k])
		m.roughness = 0.9
		b.mats[k] = m
	_designs()
	_wings()
	_lamps()
	_roofs()
	_rims()


# --- Lackdesigns: flache Vielecke dicht auf dem Blech ----------------------------

func _poly(pts: Array, at: Callable, n: Vector3) -> void:
	var tris := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	for t in range(0, tris.size(), 3):
		b.face([at.call(pts[tris[t]]), at.call(pts[tris[t + 1]]), at.call(pts[tris[t + 2]])], n)


## Türbereich zwischen den Radläufen: x -1 vorn .. 1 hinten, y 0 unten .. 1 oben
func _side(pts: Array, lift := 0.004) -> void:
	var z0: float = b.AXLES[0] + 0.5
	var z1: float = b.AXLES[1] - 0.5
	var top: float = b.SIDE_TOP if form else (0.108 if wiesel else 0.09)
	for s: float in [-1.0, 1.0]:
		_poly(pts, func(p: Vector2) -> Vector3:
			return Vector3(s * (b.W + lift), lerpf(-0.285, top, p.y), lerpf(z0, z1, p.x * 0.5 + 0.5)), Vector3(s, 0, 0))


## Haube: x -1 .. 1, y 0 an der Nase .. 1 an der Scheibe
func _hood(pts: Array, lift := 0.0035) -> void:
	var z0: float = b.NOSE + 0.04
	var z1: float = b.CAB_FRONT[0] - 0.045
	var at := func(p: Vector2) -> Vector3:
		var z := lerpf(z0, z1, p.y)
		return Vector3(p.x * ((b._wid(z) if form else b.W) - 0.08), b._top(z) + lift, z)
	if not form:
		_poly(pts, at, Vector3.UP)
		return
	# Hat die Haube einen Knick, wird das Muster dort geteilt, sonst verschwindet es im Blech
	var cuts := [0.0]
	for p: Vector2 in b.TOP:
		if p.x > z0 + 0.01 and p.x < z1 - 0.01:
			cuts.append(inverse_lerp(z0, z1, p.x))
	cuts.append(1.0)
	for i in cuts.size() - 1:
		var band := PackedVector2Array([Vector2(-2, cuts[i]), Vector2(2, cuts[i]), Vector2(2, cuts[i + 1]), Vector2(-2, cuts[i + 1])])
		for piece in Geometry2D.intersect_polygons(PackedVector2Array(pts), band):
			_poly(Array(piece), at, Vector3.UP)


## Dach hinter der Hutze: x -1 .. 1, y 0 vorn .. 1 hinten
func _roof(pts: Array, lift := 0.004) -> void:
	_poly(pts, func(p: Vector2) -> Vector3:
		return Vector3(p.x * (b.CAB_X[1] - 0.04), y + lift, lerpf(_roof0(), zr - 0.05, p.y)), Vector3.UP)


func _roof0() -> float:
	return b.ROOF_FROM if form else (0.20 if wiesel else 0.15)


static func _q(x0: float, x1: float, y0: float, y1: float) -> Array:
	return [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]


func _part(name: String, mat: String) -> void:
	b.add(name, mat, Vector3.ZERO)


func _designs() -> void:
	# Werksteam: drei Farben schräg über Tür, Haube und Dach
	for i in 3:
		var mat: String = ["xrot", "xgelb", "xblau"][i]
		var o := i * 0.28
		_side([Vector2(-0.85 + o, 0), Vector2(-0.59 + o, 0), Vector2(-0.05 + o, 1), Vector2(-0.31 + o, 1)])
		_hood([Vector2(-0.98 + o, 0), Vector2(-0.71 + o, 0), Vector2(0.14 + o, 1), Vector2(-0.13 + o, 1)])
		_part("D_werksteam_%d" % i, mat)
		_roof([Vector2(-0.80 + o, 0), Vector2(-0.54 + o, 0), Vector2(0.34 + o, 1), Vector2(0.08 + o, 1)])
		_part("D_werksteam_roof%d" % i, mat)
	# Blitz in der Zweitfarbe
	_hood([Vector2(0.30, 0.02), Vector2(-0.62, 0.56), Vector2(-0.10, 0.52), Vector2(-0.42, 0.98), Vector2(0.62, 0.36), Vector2(0.12, 0.41), Vector2(0.72, 0.02)])
	_side([Vector2(-1, 0.62), Vector2(0.05, 0.98), Vector2(-0.05, 0.66), Vector2(0.95, 0.98), Vector2(0.05, 0.10), Vector2(0.14, 0.42), Vector2(-1, 0.18)])
	_part("D_blitz_0", "yellow")
	# Flammen von vorn
	for k: Array in [["xorange", 1.0, 0.0], ["xgelb", 0.56, 0.0014]]:
		var e: float = k[1]
		var p := [Vector2(-1, 0), Vector2(1, 0)]
		for t: Vector2 in [Vector2(1, 0.95), Vector2(0.80, 0.30), Vector2(0.60, 0.88), Vector2(0.40, 0.26), Vector2(0.20, 0.74), Vector2(0, 0.36),
				Vector2(-0.20, 0.74), Vector2(-0.40, 0.26), Vector2(-0.60, 0.88), Vector2(-0.80, 0.30), Vector2(-1, 0.95)]:
			p.append(Vector2(t.x, t.y * e))
		_hood(p, 0.0035 + float(k[2]))
		_side([Vector2(-1, 0), Vector2(-1, 1), Vector2(-1 + 1.65 * e, 0.90), Vector2(-1 + 0.75 * e, 0.70), Vector2(-1 + 2.0 * e, 0.52), Vector2(-1 + 0.8 * e, 0.36),
			Vector2(-1 + 1.45 * e, 0.17), Vector2(-1 + 0.5 * e, 0)], 0.004 + float(k[2]))
		_part("D_flammen_" + k[0], k[0])
	# Zielflagge
	for black in 2:
		for i in 14:
			for j in 2:
				if (i + j) % 2 == black:
					_side(_q(-1 + i / 7.0, -1 + (i + 1) / 7.0, 0.72 + j * 0.14, 0.86 + j * 0.14))
		for i in 4:
			for j in 7:
				if (i + j) % 2 == black:
					_hood(_q(-0.36 + i * 0.18, -0.18 + i * 0.18, j / 7.0, (j + 1) / 7.0))
		_part("D_zielflagge_%d" % black, ["xweiss", "xschwarz"][black])
		for i in 8:
			for j in 8:
				if (i + j) % 2 == black:
					_roof(_q(-1 + i * 0.25, -0.75 + i * 0.25, j / 8.0, (j + 1) / 8.0))
		_part("D_zielflagge_roof%d" % black, ["xweiss", "xschwarz"][black])
	# Zweifarbig: untere Hälfte und Haubenspitze, Radläufe und Stoßstangen färbt car_look.gd
	_side(_q(-1, 1, 0, 0.56))
	_hood(_q(-1, 1, 0, 0.42))
	_part("D_zweifarbig_0", "yellow")
	_side(_q(-1, 1, 0.56, 0.64))
	_hood(_q(-1, 1, 0.42, 0.47))
	_part("D_zweifarbig_1", "xweiss")
	# Waldtarn
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for m in 3:
		for area: Array in [["_hood", 6, 0.30, 0.17], ["_side", 5, 0.32, 0.30], ["_roof", 5, 0.34, 0.17]]:
			for i in int(area[1]):
				var c := Vector2(r.randf_range(-0.9, 0.9), r.randf_range(0.08, 0.92))
				var p := []
				for k in 7:
					var v := c + Vector2(cos(TAU * k / 7.0) * float(area[2]), sin(TAU * k / 7.0) * float(area[3])) * r.randf_range(0.5, 1.1)
					p.append(v.clamp(Vector2(-1, 0), Vector2(1, 1)))
				if not Geometry2D.triangulate_polygon(PackedVector2Array(p)).is_empty():
					call(area[0], p, 0.0035 + m * 0.0012)
			if area[0] != "_hood":   # Haube und Seite in einem Teil
				_part("D_waldtarn_%s%d" % ["roof" if area[0] == "_roof" else "", m], ["xdunkel", "xhell", "xschwarz"][m])
	# Diagonal geteilt
	_side([Vector2(-0.25, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.45, 1)])
	_hood([Vector2(-1, 0), Vector2(0.15, 0), Vector2(-0.6, 1), Vector2(-1, 1)])
	_part("D_diagonal_0", "yellow")
	_side([Vector2(-0.45, 0), Vector2(-0.25, 0), Vector2(0.45, 1), Vector2(0.25, 1)])
	_hood([Vector2(0.15, 0), Vector2(0.30, 0), Vector2(-0.45, 1), Vector2(-0.6, 1)])
	_part("D_diagonal_1", "xschwarz")
	if b.has_method("_own_designs"):   # was nur dieses Auto trägt, etwa der zweite Balken beim Kranich
		b._own_designs()


# --- Flügel ----------------------------------------------------------------------

func _plane(at: float, z0: float, z1: float, half: float, rise: float) -> void:
	b.hexa(Vector3(-half, at, z0), Vector3(half, at, z0), Vector3(half, at + rise, z1), Vector3(-half, at + rise, z1),
		Vector3(-half, at + 0.025, z0), Vector3(half, at + 0.025, z0), Vector3(half, at + rise + 0.04, z1), Vector3(-half, at + rise + 0.04, z1))


func _wings() -> void:
	if form and b.HATCH:   # zweite Fläche über dem Dachspoiler
		_plane(y + 0.30, zr - 0.04, zr + 0.30, b.CAB_X[1], 0.05)
		_part("W_doppel_0", "red")
		for s: float in [-1.0, 1.0]:
			b.bx(Vector3(s * (b.CAB_X[1] + 0.015), y + 0.17, zr + 0.14), Vector3(0.03, 0.40, 0.46))
		_part("W_doppel_1", "yellow")
	elif form:
		_twin_wing()
	elif wiesel:
		_plane(y + 0.30, 1.16, 1.50, 0.585, 0.05)
		_part("W_doppel_0", "red")
		for s: float in [-1.0, 1.0]:
			b.bx(Vector3(s * 0.60, y + 0.17, 1.34), Vector3(0.03, 0.40, 0.46))
	else:
		_plane(0.36, 1.64, 1.98, 0.91, 0.05)
		_part("W_doppel_0", "red")
		for s: float in [-1.0, 1.0]:
			b.bx(Vector3(s * 0.925, 0.54, 1.84), Vector3(0.03, 0.44, 0.54))
	if not form:
		_part("W_doppel_1", "yellow")
	_ducktail()
	for i in 6:
		var k := (i + 0.5) / 6.0
		b.bx(Vector3(0, lerpf(y, b.CAB_Y[0], k) + 0.03, lerpf(zr, b.CAB_REAR[0], k) + 0.05), Vector3(lerpf(b.CAB_X[1], b.CAB_X[0], k) * 1.84, 0.02, 0.13))
	_part("W_lamellen_0", "black")
	_plane(y, zr - 0.10, zr + 0.20, b.CAB_X[1] - 0.02, 0.05)
	_part("W_finne_0", "red")
	b.hexa(Vector3(-0.015, y, zr - 0.62), Vector3(0.015, y, zr - 0.62), Vector3(0.015, y, zr + 0.15), Vector3(-0.015, y, zr + 0.15),
		Vector3(-0.015, y + 0.02, zr - 0.58), Vector3(0.015, y + 0.02, zr - 0.58), Vector3(0.015, y + 0.28, zr + 0.15), Vector3(-0.015, y + 0.28, zr + 0.15))
	_part("W_finne_1", "yellow")


## Zwei Flächen auf eigenen Stützen; W_doppel_2 sagt car_look.gd, dass der hohe Flügel weg muss
func _twin_wing() -> void:
	var z: float = b.TAIL - 0.34
	var half: float = b.W - 0.06
	_plane(0.44, z - 0.06, z + 0.30, half, 0.05)
	_plane(0.68, z - 0.02, z + 0.32, half, 0.05)
	_part("W_doppel_0", "red")
	for s: float in [-1.0, 1.0]:
		b.bx(Vector3(s * (half + 0.015), 0.58, z + 0.13), Vector3(0.03, 0.42, 0.46))
	_part("W_doppel_1", "yellow")
	for s: float in [-1.0, 1.0]:
		b.bx(Vector3(s * 0.44, (b._top(z) + 0.45) * 0.5, z + 0.10), Vector3(0.05, 0.47 - b._top(z), 0.16))
	_part("W_doppel_2", "black")


func _ducktail() -> void:
	var t: float = b.TAIL
	var half: float = b.W - 0.05
	var low: float = b._top(t) - 0.04 if form else 0.11
	var high := low + 0.20
	b.hexa(Vector3(-half, low, t - 0.22), Vector3(half, low, t - 0.22), Vector3(half, low, t), Vector3(-half, low, t),
		Vector3(-half + 0.02, low + 0.05, t - 0.13), Vector3(half - 0.02, low + 0.05, t - 0.13), Vector3(half - 0.02, high, t + 0.12 if form else t + 0.17), Vector3(-half + 0.02, high, t + 0.12 if form else t + 0.17))
	# Beim Dachs in der Zweitfarbe, beim Luchs mit Windabweiser auf dem Dach
	if form and b.has_method("_roof_blade"):
		_part("W_bürzel_0", "red")
		b._roof_blade()
	else:
		_part("W_bürzel_0", "yellow" if form else "red")


# --- Lampen ----------------------------------------------------------------------

func _housing(x: float, at: float, r: float, z: float) -> void:
	b.tube(Vector3(x, at, 0), r * 1.22, r * 0.94, z + 0.12, z, 12, true)


func _glass(name: String, mat: String, x: float, at: float, r: float, z: float) -> void:
	b.disc_z(Vector3(x, at, z + 0.015), r, 12, -1.0)
	b.add(name, mat)


func _lamps() -> void:
	var nose: float = b.NOSE
	# Sechserpack: zwei über den vier serienmäßigen
	var more: Array = b.MORE if form else [[-0.125, 0.19, 0.088, nose - 0.09], [0.125, 0.19, 0.088, nose - 0.09]]
	for p: Array in more:
		if form:
			b._pod_housing(p)
		else:
			_housing(p[0], p[1], p[2], p[3])
	b.add("L_sechs_0", "black")
	for i in 2:
		_glass("L_sechs_lamp%d" % (i + 5), "lamp", more[i][0], more[i][1], more[i][2], more[i][3])
	# Dachbalken
	var z := zf - 0.02
	b.bx(Vector3(0, y + 0.04, z + 0.12), Vector3(b.CAB_X[1] * 1.9, 0.04, 0.06))
	for i in 4:
		_housing(-0.42 + i * 0.28, y + 0.13, 0.085, z)
	b.add("L_dachbalken_0", "black")
	for i in 4:
		_glass("L_dachbalken_lamp%d" % (i + 1), "lamp", -0.42 + i * 0.28, y + 0.13, 0.085, z)
	# Abgeklebt: gelbe Gläser mit Kreuz in den serienmäßigen Töpfen
	var xs := [-0.36, -0.12, 0.12, 0.36] if wiesel else [-0.375, -0.125, 0.125, 0.375]
	var at := -0.02 if wiesel else -0.015
	var front := nose - (0.127 if wiesel else 0.137)
	var pods: Array = b.PODS if form else xs.map(func(x: float) -> Array: return [x, at, 0.09, front - 0.015])
	for i in 4:
		b.disc_z(Vector3(pods[i][0], pods[i][1], pods[i][3] + (0.012 if form else 0.015)), pods[i][2], 10, -1.0)
		b.add("L_abgeklebt_lamp%d" % (i + 1), "xgelb")
	for p: Array in pods:
		var z4: float = p[3] + (0.008 if form else 0.011)
		for e: float in [-1.0, 1.0]:
			var d: float = p[2] * 0.69
			b.face([Vector3(p[0] - d - 0.014, p[1] - e * d, z4), Vector3(p[0] - d + 0.014, p[1] - e * d, z4),
				Vector3(p[0] + d + 0.014, p[1] + e * d, z4), Vector3(p[0] + d - 0.014, p[1] + e * d, z4)], Vector3(0, 0, -1))
	b.add("L_abgeklebt_0", "xschwarz")


# --- Dach ------------------------------------------------------------------------

func _roofs() -> void:
	# Träger mit Ersatzrad
	var mid := (zf + zr) * 0.5 + 0.02
	var long := maxf((zr - zf) * 0.72, 0.66)
	var spares := [mid + 0.04] if long < 1.3 else [mid - 0.32, mid + 0.42]   # auf ein langes Dach passen zwei
	for s: float in [-1.0, 1.0]:
		b.bx(Vector3(s * 0.5, y + 0.06, mid), Vector3(0.03, 0.03, long))
		for e: float in [-0.42, 0.42]:
			b.bx(Vector3(s * 0.5, y + 0.02, mid + long * e), Vector3(0.04, 0.08, 0.04))
	for i in 5:
		b.bx(Vector3(0, y + 0.06, mid + long * (-0.46 + i * 0.23)), Vector3(1.0, 0.025, 0.03))
	b.add("R_ersatzrad_0", "black")
	for g: Array in [["tire", 0.31, 0.19, 0.20], ["rim", 0.19, 0.05, 0.15]]:
		for i in 14 * spares.size():
			var ring := func(k: int, r: float, h: float) -> Vector3:
				var a := TAU * k / 14.0
				return Vector3(cos(a) * r, y + 0.08 + h, spares[i / 14] + sin(a) * r)
			b.face([ring.call(i, g[1], g[3]), ring.call(i + 1, g[1], g[3]), ring.call(i + 1, g[2], g[3]), ring.call(i, g[2], g[3])], Vector3.UP)
			var out := Vector3(cos(TAU * (i + 0.5) / 14.0), 0, sin(TAU * (i + 0.5) / 14.0))
			b.face([ring.call(i, g[1], 0.0), ring.call(i + 1, g[1], 0.0), ring.call(i + 1, g[1], g[3]), ring.call(i, g[1], g[3])], out)
			b.face([ring.call(i, g[2], 0.0), ring.call(i + 1, g[2], 0.0), ring.call(i + 1, g[2], g[3]), ring.call(i, g[2], g[3])], -out)
		b.add("R_ersatzrad_" + g[0], g[0])
	# Zwei Antennen, eine mit Wimpel
	var za := zr - 0.25
	for s: float in [-1.0, 1.0]:
		var x := s * 0.42
		b.hexa(Vector3(x - 0.008, y, za), Vector3(x + 0.008, y, za), Vector3(x + 0.008, y, za + 0.02), Vector3(x - 0.008, y, za + 0.02),
			Vector3(x - 0.006, y + 0.8, za + 0.38), Vector3(x + 0.006, y + 0.8, za + 0.38), Vector3(x + 0.006, y + 0.8, za + 0.39), Vector3(x - 0.006, y + 0.8, za + 0.39))
	b.add("R_antennen_0", "black")
	b.bx(Vector3(0.42, y + 0.72, za + 0.51), Vector3(0.012, 0.15, 0.26))
	b.add("R_antennen_1", "xorange")
	# Startnummer, von hinten lesbar
	var z0 := _roof0() + 0.02
	var z1 := zr - (0.04 if form else 0.10)
	var edge := minf(0.08, (z1 - z0) * 0.12)
	_slab(-0.42, 0.42, z0, z1, 0.004)
	b.add("R_nummer_0", "xweiss")
	var digits := [[-0.20, [0, 2, 3, 4, 6]], [0.20, [0, 2, 5]]] if wiesel else [[0.0, [0, 1, 2, 3, 4, 5, 6]]]
	if form:
		digits = []
		for i: int in b.NUMBER.length():
			digits.append([(i - (b.NUMBER.length() - 1) * 0.5) * 0.40, b.DIGITS[b.NUMBER[i]]])
	for d: Array in digits:
		for k: int in d[1]:
			_segment(d[0], k, z0 + edge, z1 - edge)
	b.add("R_nummer_1", "xschwarz")
	# Offene Dachluke
	var h := z1 - (0.18 if z1 - z0 > 0.5 else 0.0)
	_slab(-0.40, 0.40, z0, h, 0.004)
	b.add("R_luke_0", "xschwarz")
	b.hexa(Vector3(-0.36, y + 0.02, z0 + 0.05), Vector3(0.36, y + 0.02, z0 + 0.05), Vector3(0.36, y + 0.16, h - 0.05), Vector3(-0.36, y + 0.16, h - 0.05),
		Vector3(-0.36, y + 0.045, z0 + 0.05), Vector3(0.36, y + 0.045, z0 + 0.05), Vector3(0.36, y + 0.185, h - 0.05), Vector3(-0.36, y + 0.185, h - 0.05))
	b.add("R_luke_1", "red")


func _slab(x0: float, x1: float, z0: float, z1: float, lift: float) -> void:
	b.face([Vector3(x0, y + lift, z0), Vector3(x1, y + lift, z0), Vector3(x1, y + lift, z1), Vector3(x0, y + lift, z1)], Vector3.UP)


## Balken 0..6 einer Sieben-Segment-Ziffer, oben ist vorn
func _segment(x: float, k: int, z0: float, z1: float) -> void:
	const HALF := 0.12
	var T := minf(0.065, (z1 - z0) * 0.2)
	var mid := (z0 + z1) * 0.5
	match k:
		0: _slab(x - HALF, x + HALF, z0, z0 + T, 0.0055)
		3: _slab(x - HALF, x + HALF, mid - T * 0.5, mid + T * 0.5, 0.0055)
		6: _slab(x - HALF, x + HALF, z1 - T, z1, 0.0055)
		1: _slab(x - HALF, x - HALF + T, z0, mid, 0.0055)
		2: _slab(x + HALF - T, x + HALF, z0, mid, 0.0055)
		4: _slab(x - HALF, x - HALF + T, mid, z1, 0.0055)
		5: _slab(x + HALF - T, x + HALF, mid, z1, 0.0055)


# --- Felgen ----------------------------------------------------------------------

func _circle(c: Vector3, r: float, seg: int, s: float) -> void:
	var p := []
	for i in seg:
		p.append(c + Vector3(0, cos(TAU * i / seg) * r, sin(TAU * i / seg) * r))
	b.face(p, Vector3(s, 0, 0))


## Speiche von r0 nach r1; turn = Verdrehung des äußeren Endes, w = halbe Breiten, x = Lage auf der Achse
func _spoke(s: float, a: float, r0: float, w0: float, x0: float, r1: float, w1: float, x1: float, turn := 0.0) -> void:
	var d0 := Vector3(0, cos(a), sin(a))
	var t0 := Vector3(0, -sin(a), cos(a))
	var d1 := Vector3(0, cos(a + turn), sin(a + turn))
	var t1 := Vector3(0, -sin(a + turn), cos(a + turn))
	var x := Vector3(s, 0, 0)
	b.face([d0 * r0 - t0 * w0 + x * x0, d0 * r0 + t0 * w0 + x * x0, d1 * r1 + t1 * w1 + x * x1, d1 * r1 - t1 * w1 + x * x1], x)


func _rims() -> void:
	for kind: String in ["stern", "vierloch", "achtspeiche", "turbolüfter", "kreuzgitter", "dreispeiche", "ypsilon"]:
		for s: float in [-1.0, 1.0]:
			b.ring(s * 0.142, 0.24, s * 0.142, 0.205, 16, Vector2(s, 0))
			b.ring(s * 0.142, 0.205, s * 0.08, 0.195, 16, Vector2(0, -1))
			var hub := 0.065
			match kind:
				"stern":
					for k in 5:
						_spoke(s, TAU * k / 5.0, 0.05, 0.030, 0.115, 0.21, 0.024, 0.128)
				"vierloch":
					hub = 0.095
					for k in 4:
						_spoke(s, TAU * (k + 0.5) / 4.0, 0.085, 0.060, 0.115, 0.205, 0.095, 0.125)
				"achtspeiche":
					hub = 0.07
					for k in 8:
						_spoke(s, TAU * k / 8.0, 0.05, 0.016, 0.118, 0.165, 0.014, 0.122)
						_spoke(s, TAU * k / 8.0, 0.165, 0.014, 0.122, 0.207, 0.045, 0.130)
				"turbolüfter":
					b.ring(s * 0.135, 0.206, s * 0.135, 0.06, 20, Vector2(s, 0))
					b.ring(s * 0.135, 0.06, s * 0.150, 0.045, 12, Vector2(s, 0.5))
					_circle(Vector3(s * 0.150, 0, 0), 0.045, 12, s)
				"kreuzgitter":
					hub = 0.075
					for k in 10:
						for e: float in [-0.45, 0.45]:
							_spoke(s, TAU * k / 10.0, 0.06, 0.009, 0.118, 0.207, 0.009, 0.126, e)
				"dreispeiche":
					hub = 0.08
					for k in 3:
						_spoke(s, TAU * k / 3.0, 0.04, 0.050, 0.118, 0.207, 0.075, 0.130)
				"ypsilon":
					hub = 0.068
					for k in 6:
						_spoke(s, TAU * k / 6.0, 0.05, 0.018, 0.118, 0.12, 0.014, 0.121)
						for e: float in [-0.3, 0.3]:
							_spoke(s, TAU * k / 6.0, 0.115, 0.011, 0.121, 0.207, 0.011, 0.130, e)
			if kind != "turbolüfter":
				b.ring(s * 0.120, hub, s * 0.120, 0.03, 12, Vector2(s, 0))
		b.add("F_" + kind, "rim", Vector3.ZERO)
		for s: float in [-1.0, 1.0]:
			b.ring(s * 0.066, 0.2, s * 0.066, 0.0, 16, Vector2(s, 0))
			if kind == "turbolüfter":
				for k in 14:
					_spoke(s, TAU * k / 14.0, 0.075, 0.006, 0.137, 0.195, 0.011, 0.137, 0.5)
			else:
				_circle(Vector3(s * 0.119, 0, 0), 0.031, 8, s)
		b.add("B_" + kind, "black", Vector3.ZERO)
