extends "res://tools/build_falke.gd"
## Erzeugt das Startauto der Karriere (scenes/car/wiesel.scn): kurzer, eckiger Kleinwagen mit
## steilem Heck. Nach Änderungen:
##   godot --headless --path . -s res://tools/build_wiesel.gd
## Teilenamen wie beim Falken, damit Schaden und Lack genauso funktionieren.

var RADIUS := 0.31
var TRACK := [0.70, 0.70]       ## halbe Spurweite vorn, hinten
var TIRE_WIDTH := [0.88, 0.88]  ## gegenüber dem Falken
var SMOKE := Vector3(0, 0.14, -1.15)


func _init() -> void:
	OUT = "res://scenes/car/wiesel.scn"
	W = 0.76
	NOSE = -1.72
	TAIL = 1.62
	TOP = [Vector2(-1.70, 0.05), Vector2(-0.84, 0.15), Vector2(1.10, 0.17), Vector2(1.62, 0.16)]
	AXLES = [-1.12, 1.10]
	FLARE_X = 0.86
	CAB_Y = [0.14, 0.66]
	CAB_X = [0.70, 0.58]
	CAB_FRONT = [-0.84, -0.34]
	CAB_REAR = [1.56, 1.20]


func _hull() -> void:
	var side: Array[Vector2] = []
	for p: Vector2 in TOP:
		side.append(p - Vector2(0, SHOULDER))
	side.append_array([Vector2(TAIL, -0.26), Vector2(TAIL - 0.02, FLOOR)])
	for i in [1, 0]:
		for k in range(5, -1, -1):
			side.append(ARCH[k] + Vector2(AXLES[i], 0))
	side.append_array([Vector2(NOSE + 0.02, FLOOR), Vector2(NOSE, -0.24), Vector2(NOSE, -0.06)])
	var poly := PackedVector2Array(side)
	var tris := Geometry2D.triangulate_polygon(poly)
	assert(tris.size() > 0)
	for s in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			face([v(s * W, poly[tris[t]]), v(s * W, poly[tris[t + 1]]), v(s * W, poly[tris[t + 2]])], Vector3(s, 0, 0))
		for i in 3:
			face([v(s * W, side[i]), v(s * W, side[i + 1]), v(s * (W - 0.06), TOP[i + 1]), v(s * (W - 0.06), TOP[i])], Vector3(s, 1, 0))
	for i in range(3, side.size()):
		var a := side[i]
		var b := side[(i + 1) % side.size()]
		var out := Vector2(b.y - a.y, a.x - b.x)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out.normalized() * 0.01, poly):
			out = -out
		face([v(-W, a), v(W, a), v(W, b), v(-W, b)], Vector3(0, out.y, out.x))
	for i in 3:
		face([v(-W + 0.06, TOP[i]), v(W - 0.06, TOP[i]), v(W - 0.06, TOP[i + 1]), v(-W + 0.06, TOP[i + 1])], Vector3.UP)
	for e in [0, 3]:
		face([v(-W, side[e]), v(W, side[e]), v(W - 0.06, TOP[e]), v(-W + 0.06, TOP[e])], Vector3(0, 0, -1 if e == 0 else 1))
	add("Hull", "red", Vector3.ZERO)
	bx(Vector3(0, -0.2, -0.05), Vector3(1.10, 0.34, 3.1))
	add("Underbody", "black", Vector3.ZERO)


func _cabin() -> void:
	hexa(_cab(-1, 0, 0), _cab(1, 0, 0), _cab(1, 0, 1), _cab(-1, 0, 1), _cab(-1, 1, 0), _cab(1, 1, 0), _cab(1, 1, 1), _cab(-1, 1, 1))
	add("Cabin", "red", Vector3(0, 0.35, 0.35))
	# Große Tür, kurzes hinteres Fenster, breite Säule wie bei einem Dreitürer
	for s in [-1.0, 1.0]:
		_side_glass(s, -0.70, 0.36, -0.32, 0.36)
		_side_glass(s, 0.45, 1.12, 0.45, 0.95)
		add("Windows" + ("L" if s < 0 else "R"), "glass")
	_screen(0, 0.09, 0.90, 0.08, 0.012)
	add("Windshield", "glass")
	_screen(1, 0.30, 0.90, 0.09, 0.012)
	add("RearWindow", "glass")
	var f := _screen_pt(0, 0.0, 0.0)
	var up := (_screen_pt(0, 0.0, 1.0) - f).normalized()
	var n := Vector3(0, -up.z, up.y) * signf(-up.y)
	for x in [-0.40, 0.10]:
		var p := _screen_pt(0, x, 0.10) + n * 0.022
		var q := _screen_pt(0, x + 0.28, 0.32) + n * 0.022
		face([p, p + up * 0.028, q + up * 0.028, q], n)
	add("Wipers", "black")
	# Lufthutze vorn auf dem Dach
	hexa(Vector3(-0.17, CAB_Y[1], -0.16), Vector3(0.17, CAB_Y[1], -0.16), Vector3(0.17, CAB_Y[1], 0.14), Vector3(-0.17, CAB_Y[1], 0.14),
		Vector3(-0.17, CAB_Y[1] + 0.09, -0.16), Vector3(0.17, CAB_Y[1] + 0.09, -0.16), Vector3(0.15, CAB_Y[1] + 0.01, 0.14), Vector3(-0.15, CAB_Y[1] + 0.01, 0.14))
	add("RoofVent", "red")
	bx(Vector3(0, CAB_Y[1] + 0.045, -0.165), Vector3(0.28, 0.055, 0.02))
	add("RoofVentSlot", "black")
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.66), Vector3(0.44, 0.012, 0.92))
	add("RoofStripe", "yellow")


func _front() -> void:
	_on_hood(-0.22, 0.22, -1.68, -0.88, 0.006)
	add("HoodStripe", "yellow")
	for s in [-1.0, 1.0]:
		for i in 2:
			_on_hood(s * 0.32, s * 0.54, -1.24 + i * 0.13, -1.17 + i * 0.13, 0.008)
		add("HoodVent" + ("L" if s < 0 else "R"), "black")
	_on_hood(-0.64, 0.64, -0.885, -0.855, 0.007)
	for s in [-1.0, 1.0]:
		_on_hood(s * 0.62, s * 0.65, -1.68, -0.855, 0.007)
	add("HoodSeam", "seam")
	bx(Vector3(0, -0.06, NOSE - 0.005), Vector3(1.44, 0.15, 0.05))
	add("Grille", "black")
	for i in 3:
		bx(Vector3(0, -0.095 + i * 0.035, NOSE - 0.032), Vector3(0.84, 0.012, 0.012))
	add("GrilleSlats", "grey")
	# Runde Augen statt der Rechtecke des Falken
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		disc_z(Vector3(s * 0.545, -0.06, NOSE - 0.04), 0.095, 10, -1.0)
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.69, -0.06, NOSE - 0.02), Vector3(0.05, 0.10, 0.05))
		add("Indicator" + n, "orange")
	wedge(0.78, 0.72, -0.34, -0.15, NOSE + 0.06, NOSE - 0.09, 0.035)
	add("BumperFront", "red")
	bx(Vector3(0, -0.175, NOSE - 0.085), Vector3(1.46, 0.035, 0.03))
	add("BumperStrip", "black")
	bx(Vector3(0, -0.27, NOSE - 0.085), Vector3(0.90, 0.08, 0.03))
	add("Intake", "black")
	bx(Vector3(0, -0.365, NOSE), Vector3(1.48, 0.035, 0.22))
	add("Splitter", "black")
	bx(Vector3(0, -0.13, NOSE - 0.10), Vector3(0.96, 0.03, 0.05))
	add("LightPod", "black")
	var xs := [-0.36, -0.12, 0.12, 0.36]
	for i in 4:
		tube(Vector3(xs[i], -0.02, 0), 0.108, 0.082, NOSE - 0.02, NOSE - 0.14, 10, true)
	add("PodHousing", "black")
	for i in 4:
		disc_z(Vector3(xs[i], -0.02, NOSE - 0.125), 0.087, 10, -1.0)
		add("PodLamp%d" % (i + 1), "lamp")


func _sides() -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * (W + 0.006)
		bx(Vector3(s * (W + 0.005), -0.315, -0.01), Vector3(0.07, 0.07, 1.16))
		add("Skirt" + n, "black")
		bx(Vector3(x, 0.035, -0.01), Vector3(0.016, 0.05, 1.10))
		add("SideStripe" + n, "yellow")
		for z in [-0.55, 0.42]:
			bx(Vector3(x, -0.115, z), Vector3(0.012, 0.33, 0.028))
		add("DoorSeam" + n, "seam")
		bx(Vector3(x + s * 0.008, -0.045, 0.32), Vector3(0.02, 0.03, 0.12))
		add("DoorHandle" + n, "black")
		bx(Vector3(x, -0.135, -0.08), Vector3(0.014, 0.25, 0.44))
		add("DoorPanel" + n, "white")
		# Startnummer 27
		_digits(Vector3(x + s * 0.009, -0.135, -0.08), s)
		add("Number" + n, "black")
		bx(Vector3(s * 0.77, 0.225, -0.60), Vector3(0.16, 0.10, 0.09))
		add("Mirror" + n, "red")
		bx(Vector3(s * 0.77, 0.225, -0.553), Vector3(0.12, 0.065, 0.012))
		add("MirrorGlass" + n, "glass")
		for ax in 2:
			bx(Vector3(s * 0.71, -0.43, AXLES[ax] + 0.44), Vector3(0.25, 0.22, 0.02))
			add("Mudflap" + ("F" if ax == 0 else "R") + n, "black")


## Balken der Sieben-Segment-Ziffern 2 und 7, von beiden Seiten richtig herum lesbar
func _digits(c: Vector3, s: float) -> void:
	var right := -s   # für den Betrachter rechts: auf der rechten Wagenseite zur Nase hin
	for e: Array in [[-0.085, [0, 2, 3, 4, 6]], [0.085, [0, 2, 5]]]:
		var z: float = c.z + float(e[0]) * right
		for k: int in e[1]:
			match k:
				0, 3, 6:
					bx(Vector3(c.x, c.y + {0: 0.08, 3: 0.0, 6: -0.08}[k], z), Vector3(0.012, 0.028, 0.12))
				_:   # 2 oben rechts, 4 unten links, 5 unten rechts
					bx(Vector3(c.x, c.y + (0.04 if k == 2 else -0.04), z + (-0.046 if k == 4 else 0.046) * right), Vector3(0.012, 0.10, 0.028))


func _rear() -> void:
	bx(Vector3(0, 0.0, TAIL + 0.005), Vector3(1.44, 0.15, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.62, 0.02, TAIL + 0.03), Vector3(0.18, 0.17, 0.03))
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.49, 0.02, TAIL + 0.03), Vector3(0.06, 0.13, 0.03))
		add("ReverseLight" + n, "white")
	bx(Vector3(0, 0.0, TAIL + 0.03), Vector3(0.46, 0.10, 0.02))
	add("Plate", "yellow")
	wedge(0.78, 0.72, -0.32, -0.11, TAIL - 0.05, TAIL + 0.10, 0.035)
	add("BumperRear", "red")
	bx(Vector3(0, -0.145, TAIL + 0.095), Vector3(1.46, 0.04, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.32, TAIL + 0.01), Vector3(1.10, 0.07, 0.14))
	add("Diffuser", "black")
	tube(Vector3(0.50, -0.315, 0), 0.06, 0.042, TAIL - 0.05, TAIL + 0.17, 8)
	add("Exhaust", "grey")
	_wing()


## Dachspoiler an der Heckklappe
func _wing() -> void:
	var y: float = CAB_Y[1]
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.40, y + 0.03, 1.22), Vector3(0.05, 0.10, 0.14))
		add("WingPost" + n, "black")
		var x: float = s * 0.60
		hexa(Vector3(x - 0.018, y - 0.03, 1.14), Vector3(x + 0.018, y - 0.03, 1.14), Vector3(x + 0.018, y - 0.03, 1.56), Vector3(x - 0.018, y - 0.03, 1.56),
			Vector3(x - 0.018, y + 0.11, 1.14), Vector3(x + 0.018, y + 0.11, 1.14), Vector3(x + 0.018, y + 0.19, 1.60), Vector3(x - 0.018, y + 0.19, 1.60))
		add("WingEnd" + n, "yellow")
	hexa(Vector3(-0.585, y + 0.07, 1.14), Vector3(0.585, y + 0.07, 1.14), Vector3(0.585, y + 0.10, 1.54), Vector3(-0.585, y + 0.10, 1.54),
		Vector3(-0.585, y + 0.095, 1.14), Vector3(0.585, y + 0.095, 1.14), Vector3(0.585, y + 0.16, 1.54), Vector3(-0.585, y + 0.16, 1.54))
	add("Wing", "red")


func _wheels(parent: Node3D) -> void:
	super(parent)
	var k := RADIUS / 0.33
	for n in ["FL", "FR", "RL", "RR"]:
		var mount := parent.get_node("Wheels/" + n) as Node3D
		var ax := 0 if n[0] == "F" else 1
		mount.position.x = -TRACK[ax] if n[1] == "L" else TRACK[ax]
		for mi in mount.get_node("Steer/Spin").get_children():
			(mi as Node3D).scale = Vector3(TIRE_WIDTH[ax], k, k)
	(parent.get_node("Body/Smoke") as Node3D).position = SMOKE


## Rallyefelge mit vier Löchern statt fünf Speichen
func _rim() -> ArrayMesh:
	for s in [-1.0, 1.0]:
		ring(s * 0.142, 0.24, s * 0.142, 0.205, 16, Vector2(s, 0))
		ring(s * 0.142, 0.205, s * 0.10, 0.195, 16, Vector2(0, -1))
		ring(s * 0.115, 0.095, s * 0.115, 0.03, 12, Vector2(s, 0))
		var x := Vector3(s, 0, 0)
		for k in 4:
			var d := TAU * (k + 0.5) / 4.0
			var r := Vector3(0, cos(d), sin(d))
			var t := Vector3(0, -sin(d), cos(d))
			var a := r * 0.085 + x * 0.115
			var b := r * 0.205 + x * 0.125
			face([a - t * 0.06, a + t * 0.06, b + t * 0.095, b - t * 0.095], x)
	return build("rim")
