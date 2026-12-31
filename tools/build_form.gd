extends "res://tools/build_wiesel.gd"
## Gemeinsame Grundlage der weiteren Karriereautos (build_dachs.gd, build_luchs.gd): beliebig viele
## Knicke in der Oberkante, eingezogene Nase, verschieden breite Radläufe vorn und hinten, Startnummer
## aus Ziffern. Teilenamen wie beim Falken; welche es geben muss und welche fehlen dürfen, steht in
## docs/CONTRACTS.md.

var TAPER := [0.0, 0.0]          ## so viel schmaler sind Nase und Heck je Seite
var FLARES := [0.90, 0.90]
var SIDE_TOP := 0.09             ## Oberkante der Lackdesigns auf der Tür
var ROOF_FROM := 0.1             ## Designs und Teile auf dem Dach beginnen hier
var NUMBER := "1"
var DOOR := [-0.6, 0.35]
var NUMBER_Z := -0.1
var STRIPE := [-0.7, 0.6, 0.05, 0.05]   ## Seitenstreifen: von, bis, Höhe, Breite
## Zusatzlampen [x, y, Halbmesser, z] und die zwei mehr beim Sechserpack
var PODS: Array = []
var MORE: Array = []
var HATCH := false               ## steiles Heck bis ans Dach: Flügel sitzen auf dem Dach statt auf dem Kofferraum

const DIGITS := {"0": [0, 1, 2, 4, 5, 6], "1": [2, 5], "2": [0, 2, 3, 4, 6], "3": [0, 2, 3, 5, 6], "4": [1, 2, 3, 5],
	"5": [0, 1, 3, 5, 6], "6": [0, 1, 3, 4, 5, 6], "7": [0, 2, 5], "8": [0, 1, 2, 3, 4, 5, 6], "9": [0, 1, 2, 3, 5, 6]}


func _wid(z: float) -> float:
	var x := W
	if z < AXLES[0] - 0.1:
		x -= TAPER[0] * clampf(remap(z, AXLES[0] - 0.1, NOSE, 0.0, 1.0), 0.0, 1.0)
	elif z > AXLES[1] + 0.1:
		x -= TAPER[1] * clampf(remap(z, AXLES[1] + 0.1, TAIL, 0.0, 1.0), 0.0, 1.0)
	return x


func _top(z: float) -> float:
	for i in TOP.size() - 1:
		if z <= TOP[i + 1].x:
			return remap(z, TOP[i].x, TOP[i + 1].x, TOP[i].y, TOP[i + 1].y)
	return TOP[-1].y


## Punkt der Seitenansicht auf der Seitenwand
func _wall(s: float, p: Vector2, inset := 0.0) -> Vector3:
	return v(s * (_wid(p.x) - inset), p)


func _hull() -> void:
	var side: Array[Vector2] = []
	var n := TOP.size()
	for p: Vector2 in TOP:
		side.append(p - Vector2(0, SHOULDER))
	side.append_array([Vector2(TAIL, -0.24), Vector2(TAIL - 0.04, FLOOR)])
	for i in [1, 0]:
		for k in range(5, -1, -1):
			side.append(ARCH[k] + Vector2(AXLES[i], 0))
	side.append_array([Vector2(NOSE + 0.04, FLOOR), Vector2(NOSE, -0.24)])
	var poly := PackedVector2Array(side)
	var tris := Geometry2D.triangulate_polygon(poly)
	assert(tris.size() > 0, "Oberkante schneidet einen Radlauf")
	for s in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			face([_wall(s, poly[tris[t]]), _wall(s, poly[tris[t + 1]]), _wall(s, poly[tris[t + 2]])], Vector3(s, 0, 0))
		for i in n - 1:
			face([_wall(s, side[i]), _wall(s, side[i + 1]), _wall(s, TOP[i + 1], 0.06), _wall(s, TOP[i], 0.06)], Vector3(s, 1, 0))
	for i in range(n - 1, side.size()):
		var a := side[i]
		var b := side[(i + 1) % side.size()]
		var out := Vector2(b.y - a.y, a.x - b.x)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out.normalized() * 0.01, poly):
			out = -out
		face([_wall(-1, a), _wall(1, a), _wall(1, b), _wall(-1, b)], Vector3(0, out.y, out.x))
	for i in n - 1:
		face([_wall(-1, TOP[i], 0.06), _wall(1, TOP[i], 0.06), _wall(1, TOP[i + 1], 0.06), _wall(-1, TOP[i + 1], 0.06)], Vector3.UP)
	for e in [0, n - 1]:
		face([_wall(-1, side[e]), _wall(1, side[e]), _wall(1, TOP[e], 0.06), _wall(-1, TOP[e], 0.06)], Vector3(0, 0, -1 if e == 0 else 1))
	add("Hull", "red", Vector3.ZERO)
	bx(Vector3(0, -0.2, (NOSE + TAIL) * 0.5), Vector3(1.1, 0.34, TAIL - NOSE - 0.3))
	add("Underbody", "black", Vector3.ZERO)


func _flares() -> void:
	for ax in 2:
		for s in [-1.0, 1.0]:
			var a: Array[Vector3] = []
			var l: Array[Vector3] = []
			var o: Array[Vector3] = []
			var z: float = AXLES[ax]
			for k in 6:
				a.append(v(s * FLARES[ax], ARCH[k] + Vector2(z, 0)))
				l.append(v(s * FLARES[ax], LIP[k] + Vector2(z, 0)))
				var b: Vector2 = BLEND[k] + Vector2(z, 0)
				var inset := 0.0
				if k == 2 or k == 3:
					b.y = _top(b.x) - 0.004
					inset = 0.055
				o.append(_wall(s, b, inset))
			for k in 5:
				var r := (a[k] + a[k + 1]) * 0.5 - Vector3(0, -0.36, z)
				r.x = 0
				r = r.normalized()
				face([a[k], a[k + 1], l[k + 1], l[k]], Vector3(s, 0, 0))
				face([l[k], l[k + 1], o[k + 1]], Vector3(s, 0, 0) + r)
				face([l[k], o[k + 1], o[k]], Vector3(s, 0, 0) + r)
				var ia := a[k]
				var ib := a[k + 1]
				ia.x = s * 0.55
				ib.x = s * 0.55
				face([a[k], a[k + 1], ib, ia], -r)
			for k in [0, 5]:
				var inner := a[k]
				inner.x = s * W
				face([a[k], l[k], o[k], inner], Vector3.DOWN)
			var n := ("F" if ax == 0 else "R") + ("L" if s < 0 else "R")
			add("Flare" + n, "red")
			bx(Vector3(s * (FLARES[ax] - 0.14), -0.43, z + 0.46), Vector3(0.25, 0.22, 0.02))
			add("Mudflap" + n, "black")


## glass = Seitenscheiben [unten von, bis, oben von, bis], rear = Heckscheibe [unten, oben]
func _body_cabin(glass: Array, rear: Array, pillar := 0.09) -> void:
	hexa(_cab(-1, 0, 0), _cab(1, 0, 0), _cab(1, 0, 1), _cab(-1, 0, 1), _cab(-1, 1, 0), _cab(1, 1, 0), _cab(1, 1, 1), _cab(-1, 1, 1))
	add("Cabin", "red", Vector3(0, 0.3, 0.3))
	for s in [-1.0, 1.0]:
		for g: Array in glass:
			_side_glass(s, g[0], g[1], g[2], g[3])
		add("Windows" + ("L" if s < 0 else "R"), "glass")
	_screen(0, 0.07, 0.91, pillar, 0.012)
	add("Windshield", "glass")
	_screen(1, rear[0], rear[1], 0.10, 0.012)
	add("RearWindow", "glass")
	var f := _screen_pt(0, 0.0, 0.0)
	var up := (_screen_pt(0, 0.0, 1.0) - f).normalized()
	var n := Vector3(0, -up.z, up.y) * signf(-up.y)
	for x in [-0.40, 0.10]:
		var p := _screen_pt(0, x, 0.10) + n * 0.022
		var q := _screen_pt(0, x + 0.28, 0.32) + n * 0.022
		face([p, p + up * 0.028, q + up * 0.028, q], n)
	add("Wipers", "black")


## Hutze vorn auf dem Dach
func _vent(z: float, long: float) -> void:
	var y: float = CAB_Y[1]
	hexa(Vector3(-0.17, y, z), Vector3(0.17, y, z), Vector3(0.17, y, z + long), Vector3(-0.17, y, z + long),
		Vector3(-0.17, y + 0.08, z), Vector3(0.17, y + 0.08, z), Vector3(0.15, y + 0.01, z + long), Vector3(-0.15, y + 0.01, z + long))
	add("RoofVent", "red")
	bx(Vector3(0, y + 0.04, z - 0.005), Vector3(0.28, 0.05, 0.02))
	add("RoofVentSlot", "black")


func _sides() -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * (W + 0.006)
		bx(Vector3(s * (W + 0.004), -0.315, (AXLES[0] + AXLES[1]) * 0.5), Vector3(0.07, 0.07, AXLES[1] - AXLES[0] - 0.96))
		add("Skirt" + n, "black")
		bx(Vector3(x, STRIPE[2], (STRIPE[0] + STRIPE[1]) * 0.5), Vector3(0.016, STRIPE[3], STRIPE[1] - STRIPE[0]))
		add("SideStripe" + n, "yellow")
		for z: float in DOOR:
			bx(Vector3(x, -0.115, z), Vector3(0.012, 0.33, 0.028))
		add("DoorSeam" + n, "seam")
		bx(Vector3(x + s * 0.008, -0.045, DOOR[1] - 0.10), Vector3(0.02, 0.03, 0.12))
		add("DoorHandle" + n, "black")
		bx(Vector3(x, -0.135, NUMBER_Z), Vector3(0.014, 0.25, 0.44))
		add("DoorPanel" + n, "white")
		_digits(Vector3(x + s * 0.009, -0.135, NUMBER_Z), s)
		add("Number" + n, "black")
		var m := Vector3(s * (W + 0.02), _top(CAB_FRONT[0]) + 0.075, CAB_FRONT[0] + 0.26)
		bx(m, Vector3(0.16, 0.10, 0.09))
		add("Mirror" + n, "red")
		bx(m + Vector3(0, 0, 0.047), Vector3(0.12, 0.065, 0.012))
		add("MirrorGlass" + n, "glass")


func _digits(c: Vector3, s: float) -> void:
	var right := -s
	for i in NUMBER.length():
		var z := c.z + ((i - (NUMBER.length() - 1) * 0.5) * 0.17) * right
		for k: int in DIGITS[NUMBER[i]]:
			if k % 3 == 0:
				bx(Vector3(c.x, c.y + 0.08 - 0.08 * (k / 3), z), Vector3(0.012, 0.028, 0.12))
			else:
				bx(Vector3(c.x, c.y + (0.04 if k < 3 else -0.04), z + (-0.046 if k in [1, 4] else 0.046) * right), Vector3(0.012, 0.10, 0.028))


## Zusatzlampen nach PODS auf Haltern
func _pods() -> void:
	for p: Array in PODS:
		_pod_housing(p)
	add("PodHousing", "black")
	for i in PODS.size():
		disc_z(Vector3(PODS[i][0], PODS[i][1], PODS[i][3] + 0.015), PODS[i][2], 12, -1.0)
		add("PodLamp%d" % (i + 1), "lamp")


func _pod_housing(p: Array) -> void:
	var c := Vector3(p[0], p[1], 0)
	tube(c, p[2] * 1.22, p[2] * 0.94, p[3] + 0.12, p[3], 12, true)
	bx(Vector3(p[0], p[1] - p[2] * 1.25, p[3] + 0.08), Vector3(0.05, p[2] * 0.8, 0.05))


## Fläche auf der Seitenwand, pts = Vieleck aus (z, y)
func _side_poly(pts: Array, lift := 0.006) -> void:
	var tris := Geometry2D.triangulate_polygon(PackedVector2Array(pts))
	for s in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			face([_wall(s, pts[tris[t]], -lift), _wall(s, pts[tris[t + 1]], -lift), _wall(s, pts[tris[t + 2]], -lift)], Vector3(s, 0, 0))


## Dachspoiler über der Heckklappe (Wahl "gross" bei HATCH)
func _roof_wing() -> void:
	var y: float = CAB_Y[1]
	var z: float = CAB_REAR[1]
	var half: float = CAB_X[1]
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * half * 0.66, y + 0.03, z + 0.02), Vector3(0.05, 0.10, 0.14))
		add("WingPost" + n, "black")
		var x: float = s * (half + 0.015)
		hexa(Vector3(x - 0.018, y - 0.03, z - 0.06), Vector3(x + 0.018, y - 0.03, z - 0.06), Vector3(x + 0.018, y - 0.03, z + 0.36), Vector3(x - 0.018, y - 0.03, z + 0.36),
			Vector3(x - 0.018, y + 0.11, z - 0.06), Vector3(x + 0.018, y + 0.11, z - 0.06), Vector3(x + 0.018, y + 0.19, z + 0.40), Vector3(x - 0.018, y + 0.19, z + 0.40))
		add("WingEnd" + n, "yellow")
	hexa(Vector3(-half, y + 0.07, z - 0.06), Vector3(half, y + 0.07, z - 0.06), Vector3(half, y + 0.10, z + 0.34), Vector3(-half, y + 0.10, z + 0.34),
		Vector3(-half, y + 0.095, z - 0.06), Vector3(half, y + 0.095, z - 0.06), Vector3(half, y + 0.16, z + 0.34), Vector3(-half, y + 0.16, z + 0.34))
	add("Wing", "red")


## Hoher Heckflügel auf zwei Stützen (Wahl "gross")
func _high_wing(y: float, half: float, z: float) -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * 0.46
		var b := _top(z) - 0.02
		hexa(Vector3(x - 0.025, b, z - 0.12), Vector3(x + 0.025, b, z - 0.12), Vector3(x + 0.025, b, z + 0.12), Vector3(x - 0.025, b, z + 0.12),
			Vector3(x - 0.025, y + 0.02, z), Vector3(x + 0.025, y + 0.02, z), Vector3(x + 0.025, y + 0.02, z + 0.22), Vector3(x - 0.025, y + 0.02, z + 0.22))
		add("WingPost" + n, "black")
		bx(Vector3(s * (half + 0.015), y + 0.03, z + 0.13), Vector3(0.03, 0.20, 0.46))
		add("WingEnd" + n, "yellow")
	hexa(Vector3(-half, y, z - 0.08), Vector3(half, y, z - 0.08), Vector3(half, y + 0.04, z + 0.32), Vector3(-half, y + 0.04, z + 0.32),
		Vector3(-half, y + 0.025, z - 0.08), Vector3(half, y + 0.025, z - 0.08), Vector3(half, y + 0.09, z + 0.32), Vector3(-half, y + 0.09, z + 0.32))
	add("Wing", "red")
