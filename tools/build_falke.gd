extends SceneTree
## Erzeugt das Modell des Falke B8 (scenes/car/falke_b8.scn). Nach Aenderungen:
##   godot --headless --path . -s res://tools/build_falke.gd
## Vorwaerts = -Z, Masse in Metern, Ursprung wie Car. Jedes Teil hat genau ein
## Material (der Ghost faerbt pro Teil um) und seinen Ursprung in der Teilmitte
## (daraus berechnet car.gd die Dellen). Von car.gd benutzte Namen: PodLamp1-4,
## WindshieldCrack, Smoke, Wheels/<FL|FR|RL|RR>/Steer/Spin. Was car_look.gd umfärbt oder ausblendet,
## steht dort. build_wiesel.gd erbt von hier und ändert Maße und einzelne Teile.

var OUT := "res://scenes/car/falke_b8.scn"
var W := 0.84            ## halbe Breite der Karosserie
var NOSE := -2.0
var TAIL := 1.98
## Oberkante (z, y) von der Nase bis zum Heck
var TOP: Array = [Vector2(-1.98, 0.06), Vector2(-0.86, 0.14), Vector2(1.40, 0.16), Vector2(1.98, 0.14)]
const SHOULDER := 0.045    ## so weit liegt die Seitenkante unter der Oberkante
const FLOOR := -0.34
var AXLES: Array = [-1.3, 1.25]
## Radlauf (dz, y): Ausschnitt, Aussenkante der Verbreiterung, Auslauf in die Seite
var ARCH := [Vector2(-0.42, FLOOR), Vector2(-0.42, -0.19), Vector2(-0.25, 0.01), Vector2(0.25, 0.01), Vector2(0.42, -0.19), Vector2(0.42, FLOOR)]
var LIP := [Vector2(-0.47, FLOOR), Vector2(-0.47, -0.17), Vector2(-0.28, 0.045), Vector2(0.28, 0.045), Vector2(0.47, -0.17), Vector2(0.47, FLOOR)]
var BLEND := [Vector2(-0.62, FLOOR), Vector2(-0.60, -0.12), Vector2(-0.38, 0.0), Vector2(0.38, 0.0), Vector2(0.60, -0.12), Vector2(0.62, FLOOR)]
var FLARE_X := 0.95
# Dachaufbau: unten / oben
var CAB_Y := [0.13, 0.57]
var CAB_X := [0.74, 0.59]
var CAB_FRONT := [-0.86, -0.28]
var CAB_REAR := [1.38, 0.94]

var mats := {}
var body: Node3D
var vs := PackedVector3Array()
var ns := PackedVector3Array()
var uvs := PackedVector2Array()


func _initialize() -> void:
	_materials()
	var root_node := Node3D.new()
	root_node.name = "Visual"
	body = Node3D.new()
	body.name = "Body"
	root_node.add_child(body)
	_hull()
	_flares()
	_cabin()
	_front()
	_sides()
	_rear()
	_damage_parts()
	_wheels(root_node)
	_own(root_node, root_node)
	var ps := PackedScene.new()
	ps.pack(root_node)
	var err := ResourceSaver.save(ps, OUT, ResourceSaver.FLAG_COMPRESS)
	print(OUT, ": ", body.get_child_count(), " Teile, Speichern: ", error_string(err))
	root_node.free()
	if err == OK:
		err = _build_extras()
	quit(0 if err == OK else 1)


## Anbauteile der Garage in eine eigene Szene
func _build_extras() -> Error:
	body = Node3D.new()
	body.name = "Extras"
	(load("res://tools/build_extras.gd") as GDScript).new().build(self, "wiesel" in OUT)
	_own(body, body)
	var ps := PackedScene.new()
	ps.pack(body)
	var path := OUT.replace("falke_b8", "falke").replace(".scn", "_extras.scn")
	var err := ResourceSaver.save(ps, path, ResourceSaver.FLAG_COMPRESS)
	print(path, ": ", body.get_child_count(), " Teile, Speichern: ", error_string(err))
	body.free()
	return err


# --- Teile ------------------------------------------------------------------

func _hull() -> void:
	var side: Array[Vector2] = []
	for p: Vector2 in TOP:
		side.append(p - Vector2(0, SHOULDER))
	side.append_array([Vector2(TAIL, -0.26), Vector2(1.90, FLOOR)])
	for i in [1, 0]:
		for k in range(5, -1, -1):
			side.append(ARCH[k] + Vector2(AXLES[i], 0))
	side.append_array([Vector2(-1.92, FLOOR), Vector2(NOSE, -0.24), Vector2(NOSE, -0.06)])
	var poly := PackedVector2Array(side)
	var tris := Geometry2D.triangulate_polygon(poly)
	assert(tris.size() > 0)
	for s in [-1.0, 1.0]:
		for t in range(0, tris.size(), 3):
			face([v(s * W, poly[tris[t]]), v(s * W, poly[tris[t + 1]]), v(s * W, poly[tris[t + 2]])], Vector3(s, 0, 0))
		# Gefaste Schulter
		for i in 3:
			var a: Vector2 = TOP[i]
			var b: Vector2 = TOP[i + 1]
			face([v(s * W, side[i]), v(s * W, side[i + 1]), v(s * (W - 0.06), b), v(s * (W - 0.06), a)], Vector3(s, 1, 0))
	var c := Vector2(0, -0.1)
	for i in range(3, side.size()):
		var a := side[i]
		var b := side[(i + 1) % side.size()]
		var out := Vector2(b.y - a.y, a.x - b.x)
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out.normalized() * 0.01, poly):
			out = -out
		face([v(-W, a), v(W, a), v(W, b), v(-W, b)], Vector3(0, out.y, out.x))
	for i in 3:
		face([v(-W + 0.06, TOP[i]), v(W - 0.06, TOP[i]), v(W - 0.06, TOP[i + 1]), v(-W + 0.06, TOP[i + 1])], Vector3.UP)
	# Kleine Dreiecke bzw. Stirnflaechen an Nase und Heck
	for e in [0, 3]:
		face([v(-W, side[e]), v(W, side[e]), v(W - 0.06, TOP[e]), v(-W + 0.06, TOP[e])], Vector3(0, 0, -1 if e == 0 else 1))
	add("Hull", "red", Vector3.ZERO)
	bx(Vector3(0, -0.2, 0), Vector3(1.24, 0.34, 3.7))
	add("Underbody", "black", Vector3.ZERO)


## Verbreiterungen in Wagenfarbe, laufen ohne Kante in Seite und Haube aus.
func _flares() -> void:
	for ax in 2:
		for s in [-1.0, 1.0]:
			var a: Array[Vector3] = []
			var l: Array[Vector3] = []
			var o: Array[Vector3] = []
			for k in 6:
				var z: float = AXLES[ax]
				a.append(v(s * FLARE_X, ARCH[k] + Vector2(z, 0)))
				l.append(v(s * FLARE_X, LIP[k] + Vector2(z, 0)))
				var b: Vector2 = BLEND[k] + Vector2(z, 0)
				var x := W
				if k == 2 or k == 3:
					b.y = _top(b.x) - 0.004
					x = W - 0.055
				o.append(v(s * x, b))
			for k in 5:
				var mid := Vector3(0, -0.36, AXLES[ax])
				var radial := (a[k] + a[k + 1]) * 0.5 - mid
				radial.x = 0
				face([a[k], a[k + 1], l[k + 1], l[k]], Vector3(s, 0, 0))
				face([l[k], l[k + 1], o[k + 1]], Vector3(s, 0, 0) + radial.normalized())
				face([l[k], o[k + 1], o[k]], Vector3(s, 0, 0) + radial.normalized())
				var ia := a[k]
				var ib := a[k + 1]
				ia.x = s * 0.6
				ib.x = s * 0.6
				face([a[k], a[k + 1], ib, ia], -radial)
			for k in [0, 5]:
				var inner := a[k]
				inner.x = s * W
				face([a[k], l[k], o[k], inner], Vector3.DOWN)
			add("Flare" + ("F" if ax == 0 else "R") + ("L" if s < 0 else "R"), "red")


func _cabin() -> void:
	var c := Vector3(0, 0.3, 0.3)
	hexa(_cab(-1, 0, 0), _cab(1, 0, 0), _cab(1, 0, 1), _cab(-1, 0, 1), _cab(-1, 1, 0), _cab(1, 1, 0), _cab(1, 1, 1), _cab(-1, 1, 1))
	add("Cabin", "red", c)
	# Seitenscheiben: bis hinunter zur Schulterlinie, mit B-Saeule dazwischen
	for s in [-1.0, 1.0]:
		_side_glass(s, -0.71, 0.27, -0.25, 0.27)
		_side_glass(s, 0.36, 1.17, 0.36, 0.86)
		add("Windows" + ("L" if s < 0 else "R"), "glass")
	_screen(0, 0.09, 0.90, 0.09, 0.012)
	add("Windshield", "glass")
	_screen(1, 0.14, 0.88, 0.09, 0.012)
	add("RearWindow", "glass")
	# Scheibenwischer und Lichtkante
	var f := _screen_pt(0, 0.0, 0.0)
	var up := (_screen_pt(0, 0.0, 1.0) - f).normalized()
	var n := Vector3(0, up.z, -up.y) * -1.0
	if n.z > 0: n = -n
	for x in [-0.42, 0.12]:
		var p := _screen_pt(0, x, 0.10) + n * 0.022
		var q := _screen_pt(0, x + 0.30, 0.34) + n * 0.022
		face([p, p + up * 0.028, q + up * 0.028, q], n)
	add("Wipers", "black")
	bx(Vector3(0, CAB_Y[1] + 0.025, -0.02), Vector3(0.34, 0.05, 0.26))
	add("RoofVent", "red")
	bx(Vector3(0, CAB_Y[1] + 0.027, -0.155), Vector3(0.26, 0.03, 0.02))
	add("RoofVentSlot", "black")
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.52), Vector3(0.46, 0.012, 0.80))
	add("RoofStripe", "yellow")


func _front() -> void:
	# Haube: Streifen, Luftschlitze, Fuge
	_on_hood(-0.23, 0.23, -1.95, -0.90, 0.006)
	add("HoodStripe", "yellow")
	for s in [-1.0, 1.0]:
		for i in 3:
			_on_hood(s * 0.32, s * 0.60, -1.36 + i * 0.12, -1.30 + i * 0.12, 0.008)
		add("HoodVent" + ("L" if s < 0 else "R"), "black")
	_on_hood(-0.72, 0.72, -0.905, -0.875, 0.007)
	for s in [-1.0, 1.0]:
		_on_hood(s * 0.70, s * 0.73, -1.95, -0.875, 0.007)
	add("HoodSeam", "seam")
	# Schwarze Maske mit Grill und Rechteck-Scheinwerfern
	bx(Vector3(0, -0.055, NOSE - 0.005), Vector3(1.60, 0.135, 0.05))
	add("Grille", "black")
	for i in 2:
		bx(Vector3(0, -0.075 + i * 0.045, NOSE - 0.032), Vector3(0.86, 0.014, 0.012))
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.615, -0.055, NOSE - 0.035), Vector3(0.29, 0.098, 0.03))
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.785, -0.055, NOSE - 0.02), Vector3(0.05, 0.098, 0.05))
		add("Indicator" + n, "orange")
	# Stossstange in Wagenfarbe mit schwarzer Leiste, Lufteinlass und Lippe
	wedge(0.86, 0.80, -0.34, -0.135, -1.93, -2.09, 0.035)
	add("BumperFront", "red")
	bx(Vector3(0, -0.165, -2.085), Vector3(1.62, 0.035, 0.03))
	add("BumperStrip", "black")
	bx(Vector3(0, -0.265, -2.085), Vector3(0.74, 0.085, 0.03))
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.60, -0.265, -2.085), Vector3(0.24, 0.07, 0.03))
	add("Intake", "black")
	bx(Vector3(0, -0.365, -2.00), Vector3(1.66, 0.035, 0.26))
	add("Splitter", "black")
	# Vier runde Zusatzscheinwerfer auf einem Buegel
	bx(Vector3(0, -0.125, -2.10), Vector3(1.02, 0.03, 0.05))
	add("LightPod", "black")
	var xs := [-0.375, -0.125, 0.125, 0.375]
	for i in 4:
		tube(Vector3(xs[i], -0.015, 0), 0.112, 0.085, -2.02, -2.15, 10, true)
	add("PodHousing", "black")
	for i in 4:
		disc_z(Vector3(xs[i], -0.015, -2.135), 0.09, 10, -1.0)
		add("PodLamp%d" % (i + 1), "lamp")


func _sides() -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * (W + 0.006)
		bx(Vector3(s * 0.845, -0.315, -0.025), Vector3(0.07, 0.07, 1.42))
		add("Skirt" + n, "black")
		bx(Vector3(x, 0.028, -0.025), Vector3(0.016, 0.05, 1.33))
		add("SideStripe" + n, "yellow")
		for z in [-0.62, 0.31]:
			bx(Vector3(x, -0.115, z), Vector3(0.012, 0.33, 0.028))
		add("DoorSeam" + n, "seam")
		bx(Vector3(x + s * 0.008, -0.045, 0.20), Vector3(0.02, 0.03, 0.12))
		add("DoorHandle" + n, "black")
		bx(Vector3(x, -0.135, -0.20), Vector3(0.014, 0.25, 0.44))
		add("DoorPanel" + n, "white")
		# Startnummer 8 aus dicken Balken
		var c := Vector3(x + s * 0.009, -0.135, -0.20)
		for y in [-0.085, 0.0, 0.085]:
			bx(c + Vector3(0, y, 0), Vector3(0.012, 0.034, 0.16))
		for z in [-0.063, 0.063]:
			bx(c + Vector3(0, 0, z), Vector3(0.012, 0.20, 0.034))
		add("Number" + n, "black")
		bx(Vector3(s * 0.82, 0.215, -0.60), Vector3(0.17, 0.10, 0.09))
		add("Mirror" + n, "red")
		bx(Vector3(s * 0.82, 0.215, -0.553), Vector3(0.13, 0.065, 0.012))
		add("MirrorGlass" + n, "glass")
		for ax in 2:
			bx(Vector3(s * 0.79, -0.43, AXLES[ax] + 0.47), Vector3(0.27, 0.24, 0.02))
			add("Mudflap" + ("F" if ax == 0 else "R") + n, "black")


func _rear() -> void:
	bx(Vector3(0, 0.0, TAIL + 0.005), Vector3(1.60, 0.15, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.62, 0.0, TAIL + 0.03), Vector3(0.32, 0.11, 0.03))
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.405, 0.0, TAIL + 0.03), Vector3(0.08, 0.11, 0.03))
		add("ReverseLight" + n, "white")
	bx(Vector3(0, 0.0, TAIL + 0.03), Vector3(0.46, 0.10, 0.02))
	add("Plate", "yellow")
	wedge(0.86, 0.80, -0.32, -0.10, 1.90, 2.08, 0.035)
	add("BumperRear", "red")
	bx(Vector3(0, -0.135, 2.075), Vector3(1.62, 0.04, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.32, 1.99), Vector3(1.30, 0.07, 0.16))
	for x in [-0.36, -0.12, 0.12, 0.36]:
		bx(Vector3(x, -0.36, 1.98), Vector3(0.03, 0.10, 0.20))
	add("Diffuser", "black")
	for x in [0.48, 0.62]:
		tube(Vector3(x, -0.315, 0), 0.055, 0.038, 1.95, 2.15, 8)
	add("Exhaust", "grey")
	_wing()


func _wing() -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * 0.56
		hexa(Vector3(x - 0.03, 0.12, 1.55), Vector3(x + 0.03, 0.12, 1.55), Vector3(x + 0.03, 0.12, 1.85), Vector3(x - 0.03, 0.12, 1.85),
			Vector3(x - 0.03, 0.62, 1.72), Vector3(x + 0.03, 0.62, 1.72), Vector3(x + 0.03, 0.62, 1.95), Vector3(x - 0.03, 0.62, 1.95))
		add("WingPost" + n, "black")
		x = s * 0.93
		hexa(Vector3(x - 0.02, 0.50, 1.66), Vector3(x + 0.02, 0.50, 1.66), Vector3(x + 0.02, 0.50, 2.02), Vector3(x - 0.02, 0.50, 2.02),
			Vector3(x - 0.02, 0.72, 1.56), Vector3(x + 0.02, 0.72, 1.56), Vector3(x + 0.02, 0.76, 2.12), Vector3(x - 0.02, 0.76, 2.12))
		add("WingEnd" + n, "yellow")
	hexa(Vector3(-0.91, 0.605, 1.60), Vector3(0.91, 0.605, 1.60), Vector3(0.91, 0.625, 2.08), Vector3(-0.91, 0.625, 2.08),
		Vector3(-0.91, 0.63, 1.60), Vector3(0.91, 0.63, 1.60), Vector3(0.91, 0.70, 2.08), Vector3(-0.91, 0.70, 2.08))
	add("Wing", "red")


func _damage_parts() -> void:
	_screen(0, 0.09, 0.90, 0.09, 0.03)
	add("WindshieldCrack", "white")
	(body.get_node("WindshieldCrack") as Node3D).visible = false
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	q.material = sm
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.position = Vector3(0, 0.14, -1.35)
	p.emitting = false
	p.amount = 14
	p.lifetime = 1.4
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.4, 0.05, 0.3)
	p.direction = Vector3(0, 1, 0.3)
	p.spread = 20.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.4
	p.color = Color(0.75, 0.75, 0.75, 0.8)
	body.add_child(p)


# --- Raeder -----------------------------------------------------------------

func _wheels(parent: Node3D) -> void:
	var tire := _tire()
	var rim := _rim()
	var back := _rim_back()
	var brake := _brake()
	var wheels := Node3D.new()
	wheels.name = "Wheels"
	parent.add_child(wheels)
	for n in ["FL", "FR", "RL", "RR"]:
		var mount := Node3D.new()
		mount.name = n
		mount.position = Vector3(-0.78 if n[1] == "L" else 0.78, -0.1, AXLES[0] if n[0] == "F" else AXLES[1])
		wheels.add_child(mount)
		var steer := Node3D.new()
		steer.name = "Steer"
		steer.position.y = -0.266
		mount.add_child(steer)
		var spin := Node3D.new()
		spin.name = "Spin"
		steer.add_child(spin)
		for part in [["Tire", tire], ["RimBack", back], ["Brake", brake], ["Rim", rim]]:
			var mi := MeshInstance3D.new()
			mi.name = part[0]
			mi.mesh = part[1]
			spin.add_child(mi)


func ring(x0: float, r0: float, x1: float, r1: float, seg: int, out: Vector2) -> void:
	for i in seg:
		var a := TAU * i / seg
		var b := TAU * (i + 1) / seg
		var m := (a + b) * 0.5
		var o := Vector3(out.x, cos(m) * out.y, sin(m) * out.y)
		face([Vector3(x0, cos(a) * r0, sin(a) * r0), Vector3(x0, cos(b) * r0, sin(b) * r0),
			Vector3(x1, cos(b) * r1, sin(b) * r1), Vector3(x1, cos(a) * r1, sin(a) * r1)], o)


func _tire() -> ArrayMesh:
	ring(-0.11, 0.33, 0.11, 0.33, 16, Vector2(0, 1))
	for s in [-1.0, 1.0]:
		ring(s * 0.11, 0.33, s * 0.14, 0.305, 16, Vector2(s, 1))
		ring(s * 0.14, 0.305, s * 0.14, 0.235, 16, Vector2(s, 0))
	return build("tire")


## Tiefbettfelge: Rand, Bett und fuenf breite, nach innen fallende Speichen.
func _rim() -> ArrayMesh:
	for s in [-1.0, 1.0]:
		ring(s * 0.142, 0.24, s * 0.142, 0.205, 16, Vector2(s, 0))
		ring(s * 0.142, 0.205, s * 0.07, 0.195, 16, Vector2(0, -1))
		ring(s * 0.115, 0.062, s * 0.115, 0.03, 10, Vector2(s, 0))
		ring(s * 0.115, 0.062, s * 0.07, 0.062, 10, Vector2(0, 1))
		for k in 5:
			var d := TAU * k / 5.0
			var r := Vector3(0, cos(d), sin(d))
			var t := Vector3(0, -sin(d), cos(d))
			var x := Vector3(s, 0, 0)
			var a := r * 0.05 + x * 0.115
			var b := r * 0.21 + x * 0.128
			face([a - t * 0.027, a + t * 0.027, b + t * 0.023, b - t * 0.023], x)
			for e in [-1.0, 1.0]:
				var a2: Vector3 = a + t * e * 0.027
				var b2: Vector3 = b + t * e * 0.023
				face([a2, b2, b2 - x * 0.05, a2 - x * 0.05], t * e)
	return build("rim")


func _rim_back() -> ArrayMesh:
	for s in [-1.0, 1.0]:
		ring(s * 0.066, 0.2, s * 0.066, 0.0, 16, Vector2(s, 0))
		ring(s * 0.118, 0.032, s * 0.118, 0.0, 8, Vector2(s, 0))
	return build("black")


func _brake() -> ArrayMesh:
	for s in [-1.0, 1.0]:
		ring(s * 0.072, 0.15, s * 0.072, 0.06, 14, Vector2(s, 0))
	return build("grey")


# --- Geometrie-Helfer --------------------------------------------------------

func v(x: float, p: Vector2) -> Vector3:
	return Vector3(x, p.y, p.x)


func _top(z: float) -> float:
	for i in 3:
		if z <= TOP[i + 1].x:
			return remap(z, TOP[i].x, TOP[i + 1].x, TOP[i].y, TOP[i + 1].y)
	return TOP[3].y


func _on_hood(x0: float, x1: float, z0: float, z1: float, lift: float) -> void:
	face([Vector3(x0, _top(z0) + lift, z0), Vector3(x1, _top(z0) + lift, z0),
		Vector3(x1, _top(z1) + lift, z1), Vector3(x0, _top(z1) + lift, z1)], Vector3.UP)


## Ecke des Dachaufbaus: side -1/1, u 0 unten 1 oben, e 0 vorn 1 hinten
func _cab(side: float, u: float, e: int) -> Vector3:
	var zs: Array = CAB_FRONT if e == 0 else CAB_REAR
	return Vector3(side * lerpf(CAB_X[0], CAB_X[1], u), lerpf(CAB_Y[0], CAB_Y[1], u), lerpf(zs[0], zs[1], u))


func _side_glass(s: float, zb0: float, zb1: float, zt0: float, zt1: float) -> void:
	var n := Vector3(s * (CAB_Y[1] - CAB_Y[0]), CAB_X[0] - CAB_X[1], 0).normalized() * 0.01
	var b := _cab(s, 0.07, 0)
	var t := _cab(s, 0.88, 0)
	face([Vector3(b.x, b.y, zb0) + n, Vector3(b.x, b.y, zb1) + n, Vector3(t.x, t.y, zt1) + n, Vector3(t.x, t.y, zt0) + n], n)


## Punkt auf Front- (e=0) bzw. Heckscheibe (e=1)
func _screen_pt(e: int, x: float, u: float) -> Vector3:
	var p := _cab(0, u, e)
	p.x = x
	return p


func _screen(e: int, u0: float, u1: float, margin: float, lift: float) -> void:
	var up := _screen_pt(e, 0, 1) - _screen_pt(e, 0, 0)
	var n := Vector3(0, absf(up.z), -up.y if e == 0 else up.y).normalized()
	var xb := lerpf(CAB_X[0], CAB_X[1], u0) - margin
	var xt := lerpf(CAB_X[0], CAB_X[1], u1) - margin
	face([_screen_pt(e, -xb, u0) + n * lift, _screen_pt(e, xb, u0) + n * lift,
		_screen_pt(e, xt, u1) + n * lift, _screen_pt(e, -xt, u1) + n * lift], n,
		[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


## Ebene Flaeche (konvex), Vorderseite zeigt nach out.
func face(p: Array, out: Vector3, uv: Array = []) -> void:
	for i in range(1, p.size() - 1):
		var idx := [0, i, i + 1]
		var n: Vector3 = (p[i] - p[0]).cross(p[i + 1] - p[0])
		if n.length_squared() < 1e-12:
			continue
		# Godot: Vorderseite im Uhrzeigersinn
		if n.dot(out) > 0.0:
			idx = [0, i + 1, i]
		else:
			n = -n
		for k: int in idx:
			vs.append(p[k])
			ns.append(n.normalized())
			uvs.append(uv[k] if not uv.is_empty() else Vector2.ZERO)


## Sechsflaechner: a-d unten, e-h oben (gleiche Reihenfolge)
func hexa(a: Vector3, b: Vector3, c: Vector3, d: Vector3, e: Vector3, f: Vector3, g: Vector3, h: Vector3) -> void:
	var m := (a + b + c + d + e + f + g + h) / 8.0
	for q: Array in [[a, b, c, d], [e, f, g, h], [a, b, f, e], [b, c, g, f], [c, d, h, g], [d, a, e, h]]:
		face(q, (q[0] + q[1] + q[2] + q[3]) / 4.0 - m)


func bx(c: Vector3, s: Vector3) -> void:
	var h := s * 0.5
	hexa(c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, h.z), c + Vector3(-h.x, -h.y, h.z),
		c + Vector3(-h.x, h.y, -h.z), c + Vector3(h.x, h.y, -h.z), c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z))


## Stossstange: innen breit (xi), aussen schmaler (xo), Oberkante aussen gefast
func wedge(xi: float, xo: float, y0: float, y1: float, z_in: float, z_out: float, bevel: float) -> void:
	hexa(Vector3(-xi, y0, z_in), Vector3(xi, y0, z_in), Vector3(xo, y0, z_out), Vector3(-xo, y0, z_out),
		Vector3(-xi, y1, z_in), Vector3(xi, y1, z_in), Vector3(xo, y1 - bevel * 0.3, z_out), Vector3(-xo, y1 - bevel * 0.3, z_out))


func disc_z(c: Vector3, r: float, seg: int, dir: float) -> void:
	var p := []
	for i in seg:
		var a := TAU * (i + 0.5) / seg
		p.append(c + Vector3(cos(a) * r, sin(a) * r, 0))
	face(p, Vector3(0, 0, dir))


## Rohr entlang Z, vorne (z1) offen mit Rand. closed = hinten zu: Lampentöpfe sieht man vom Fahrersitz von hinten
func tube(c: Vector3, ro: float, ri: float, z0: float, z1: float, seg: int, closed := false) -> void:
	var dir := signf(z1 - z0)
	if closed:
		disc_z(Vector3(c.x, c.y, z0), ro, seg, -dir)
	for i in seg:
		var a := TAU * (i + 0.5) / seg
		var b := TAU * (i + 1.5) / seg
		var ca := Vector3(cos(a), sin(a), 0)
		var cb := Vector3(cos(b), sin(b), 0)
		var o := ca + cb
		var p0 := Vector3(c.x, c.y, z0)
		var p1 := Vector3(c.x, c.y, z1)
		face([p0 + ca * ro, p0 + cb * ro, p1 + cb * ro, p1 + ca * ro], o)
		face([p1 + ca * ro, p1 + cb * ro, p1 + cb * ri, p1 + ca * ri], Vector3(0, 0, dir))
		face([p0 + ca * ri, p0 + cb * ri, p1 + cb * ri, p1 + ca * ri], -o)


func build(mat: String) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, mats[mat])
	vs = PackedVector3Array()
	ns = PackedVector3Array()
	uvs = PackedVector2Array()
	return m


## Schliesst das aktuelle Teil ab; Ursprung = Teilmitte, wenn nicht angegeben.
func add(part: String, mat: String, origin: Variant = null) -> void:
	var box := AABB(vs[0], Vector3.ZERO)
	for p in vs:
		box = box.expand(p)
	var o: Vector3 = box.get_center() if origin == null else origin
	for i in vs.size():
		vs[i] -= o
	var mi := MeshInstance3D.new()
	mi.name = part
	mi.mesh = build(mat)
	mi.position = o
	body.add_child(mi)


func _own(n: Node, o: Node) -> void:
	for c in n.get_children():
		c.owner = o
		_own(c, o)


func _materials() -> void:
	for d: Array in [["red", "eb1a24"], ["seam", "7a0a14"], ["yellow", "ffc714"], ["black", "15151a"], ["white", "f2f2e6"],
			["grey", "8d929c"], ["orange", "ff8a1a"], ["glass", "1b2740"], ["tire", "1b1b1e"], ["rim", "f2c65a"], ["lamp", "fff2b3"], ["tail", "e60d0d"]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(d[1])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mats[d[0]] = m
	mats.glass.roughness = 0.5
	mats.glass.metallic_specular = 0.15
	mats.rim.roughness = 0.5
	mats.rim.metallic = 0.15
	mats.lamp.emission_enabled = true
	mats.lamp.emission = Color(1, 0.9, 0.6)
	mats.lamp.emission_energy_multiplier = 0.9
	mats.tail.emission_enabled = true
	mats.tail.emission = Color(0.8, 0, 0)
