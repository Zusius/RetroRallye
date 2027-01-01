extends "res://tools/build_form.gd"
## Skorpion (scenes/car/skorpion.scn): Wüstenbuggy, breit und hoch, mit riesigen Rädern. Der Motor liegt
## offen hinter der Kabine, vorn sitzt ein Rammbügel, über dem Heck steht ein großer Flügel.
##   godot --headless --path . -s res://tools/build_skorpion.gd

const LIFT := 0.19               ## so viel höher sitzt die Karosserie über den Rädern als bei den anderen


func _init() -> void:
	OUT = "res://scenes/car/skorpion.scn"
	W = 0.98
	NOSE = -1.92
	TAIL = 1.80
	TOP = [Vector2(-1.90, 0.04), Vector2(-1.55, 0.20), Vector2(-0.84, 0.27), Vector2(0.72, 0.36), Vector2(1.80, 0.36)]
	AXLES = [-1.18, 1.10]
	# Große Radläufe für große Räder, die Kotflügel stehen wie Panzerplatten ab
	ARCH = [Vector2(-0.49, FLOOR), Vector2(-0.49, -0.19), Vector2(-0.29, 0.06), Vector2(0.29, 0.06), Vector2(0.49, -0.19), Vector2(0.49, FLOOR)]
	LIP = [Vector2(-0.56, FLOOR), Vector2(-0.57, -0.13), Vector2(-0.34, 0.17), Vector2(0.34, 0.17), Vector2(0.57, -0.13), Vector2(0.56, FLOOR)]
	BLEND = [Vector2(-0.66, FLOOR), Vector2(-0.66, -0.02), Vector2(-0.44, 0.0), Vector2(0.44, 0.0), Vector2(0.66, -0.02), Vector2(0.66, FLOOR)]
	FLARES = [1.27, 1.38]
	TAPER = [0.16, 0.03]
	CAB_Y = [0.24, 0.80]
	CAB_X = [0.88, 0.70]
	CAB_FRONT = [-0.88, -0.24]
	CAB_REAR = [0.90, 0.60]
	RADIUS = 0.48
	TRACK = [1.03, 1.11]
	TIRE_WIDTH = [1.45, 1.80]
	SMOKE = Vector3(0, 0.62, 1.10)
	SIDE_TOP = 0.16
	ROOF_FROM = 0.12
	NUMBER = "13"
	DOOR = [-0.52, 0.42]
	NUMBER_Z = -0.05
	STRIPE = [-0.60, 0.50, 0.10, 0.06]
	for x in [-0.51, -0.17, 0.17, 0.51]:
		PODS.append([x, 0.17, 0.128, NOSE + 0.06])
	MORE = [[-0.19, 0.45, 0.116, NOSE + 0.22], [0.19, 0.45, 0.116, NOSE + 0.22]]


## Sechskantrohr von a nach b
func _bar(a: Vector3, b: Vector3, r: float, r1 := -1.0) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP).normalized()
	var y := d.cross(x)
	var e := r if r1 < 0.0 else r1
	var ends := [[], []]
	for i in 6:
		var o := x * cos(TAU * i / 6.0) + y * sin(TAU * i / 6.0)
		var o1 := x * cos(TAU * (i + 1) / 6.0) + y * sin(TAU * (i + 1) / 6.0)
		face([a + o * r, a + o1 * r, b + o1 * e, b + o * e], o + o1)
		ends[0].append(a + o * r)
		ends[1].append(b + o * e)
	face(ends[0], -d)
	face(ends[1], d)


func _cabin() -> void:
	_body_cabin([[-0.66, 0.60, -0.17, 0.48]], [0.30, 0.90], 0.06)
	var y: float = CAB_Y[1]
	# Große Ansaughutze auf dem Dach
	hexa(Vector3(-0.34, y, -0.16), Vector3(0.34, y, -0.16), Vector3(0.26, y, 0.56), Vector3(-0.26, y, 0.56),
		Vector3(-0.30, y + 0.22, -0.04), Vector3(0.30, y + 0.22, -0.04), Vector3(0.20, y + 0.05, 0.58), Vector3(-0.20, y + 0.05, 0.58))
	add("RoofVent", "red")
	face([Vector3(-0.29, y + 0.03, -0.152), Vector3(0.29, y + 0.03, -0.152), Vector3(0.265, y + 0.19, -0.064), Vector3(-0.265, y + 0.19, -0.064)], Vector3(0, 0.4, -1))
	add("RoofVentSlot", "black")
	bx(Vector3(0, y + 0.004, 0.36), Vector3(0.90, 0.012, 0.16))
	add("RoofStripe", "yellow")
	# Wanne mit V8 und acht goldenen Trichtern
	bx(Vector3(0, 0.37, 1.32), Vector3(1.36, 0.05, 0.80))
	add("EngineCover", "black")
	var engine: RefCounted = (load("res://scripts/car/engine_shape.gd") as GDScript).new()
	engine.at = Transform3D(Basis.from_scale(Vector3.ONE * 1.2), Vector3(0, 0.60, 1.335))
	engine.vee({"n": 4, "pitch": 0.125, "cover": "c92a22", "rib": "e9d9d4", "leads": "24272d"}, true)
	engine.at = Transform3D.IDENTITY
	# Daneben links der Öltank, rechts die Batterie
	engine.rod(Vector3(-0.56, 0.39, 1.10), Vector3(-0.56, 0.58, 1.10), 0.080, engine.ALU, 0.074, 10)
	engine.rod(Vector3(-0.56, 0.58, 1.10), Vector3(-0.56, 0.60, 1.10), 0.034, engine.GOLD)
	engine.rod(Vector3(-0.56, 0.45, 1.10), Vector3(-0.56, 0.47, 1.10), 0.084, engine.BLACK, -1.0, 10)
	engine.pipe([Vector3(-0.50, 0.43, 1.14), Vector3(-0.44, 0.44, 1.24), Vector3(-0.28, 0.46, 1.26)], 0.018, engine.RUBBER)
	engine.box(Vector3(0.57, 0.45, 1.12), Vector3(0.16, 0.11, 0.24), engine.BLACK)
	engine.box(Vector3(0.57, 0.508, 1.12), Vector3(0.145, 0.010, 0.22), Color("3b6fc4"))
	for s in [-1.0, 1.0]:
		var c := Color("c92a22") if s > 0.0 else engine.BLACK as Color
		engine.box(Vector3(0.53, 0.518, 1.12 + s * 0.07), Vector3(0.034, 0.016, 0.034), c)
		engine.pipe([Vector3(0.53, 0.522, 1.12 + s * 0.07), Vector3(0.44, 0.51, 1.12 + s * 0.06), Vector3(0.28, 0.44, 1.12 + s * 0.05)], 0.010, c, 4)
	var block: MeshInstance3D = engine.node()
	block.name = "EngineBlock"
	body.add_child(block)
	for s in [-1.0, 1.0]:
		for i in 4:
			_bar(Vector3(s * 0.065, 0.64, 1.335 + (i - 1.5) * 0.150), Vector3(s * 0.085, 0.80, 1.335 + (i - 1.5) * 0.150), 0.035, 0.064)
	add("Trumpets", "rim", Vector3.ZERO)
	# Käfig um den Motor
	for s in [-1.0, 1.0]:
		_bar(Vector3(s * 0.72, 0.36, 0.86), Vector3(s * 0.64, 0.84, 0.72), 0.042)
		_bar(Vector3(s * 0.64, 0.84, 0.72), Vector3(s * 0.76, 0.38, 1.72), 0.042)
		_bar(Vector3(s * 0.80, 0.36, 1.22), Vector3(s * 0.70, 0.61, 1.22), 0.028)
	_bar(Vector3(-0.64, 0.84, 0.72), Vector3(0.64, 0.84, 0.72), 0.042)
	_bar(Vector3(-0.70, 0.61, 1.22), Vector3(0.70, 0.61, 1.22), 0.028)
	add("Cage", "black", Vector3.ZERO)


func _front() -> void:
	_on_hood(-0.20, 0.20, -1.53, -0.90, 0.006)
	add("HoodStripe", "yellow")
	for s in [-1.0, 1.0]:
		for i in 3:
			_on_hood(s * 0.32, s * 0.62, -1.34 + i * 0.12, -1.28 + i * 0.12, 0.012)
		add("HoodVent" + ("L" if s < 0 else "R"), "black")
	bx(Vector3(0, -0.09, NOSE - 0.005), Vector3(1.20, 0.16, 0.04))
	add("Grille", "black")
	for i in 7:
		bx(Vector3(-0.27 + i * 0.09, -0.09, NOSE - 0.03), Vector3(0.022, 0.13, 0.012))
	add("GrilleSlats", "rim")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		hexa(Vector3(s * 0.36, -0.14, NOSE - 0.03), Vector3(s * 0.62, -0.09, NOSE - 0.03), Vector3(s * 0.62, -0.09, NOSE + 0.02), Vector3(s * 0.36, -0.14, NOSE + 0.02),
			Vector3(s * 0.36, -0.06, NOSE - 0.03), Vector3(s * 0.64, 0.01, NOSE - 0.03), Vector3(s * 0.64, 0.01, NOSE + 0.02), Vector3(s * 0.36, -0.06, NOSE + 0.02))
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.67, -0.10, NOSE + 0.01), Vector3(0.05, 0.08, 0.05))
		add("Indicator" + n, "orange")
	# Rammbügel und Unterfahrschutz aus Stahl
	wedge(0.62, 0.46, -0.50, -0.24, NOSE + 0.42, NOSE - 0.10, 0.05)
	add("BumperFront", "grey")
	for s in [-1.0, 1.0]:
		_bar(Vector3(s * 0.30, -0.26, NOSE - 0.02), Vector3(s * 0.30, 0.02, NOSE - 0.24), 0.042)
		_bar(Vector3(s * 0.30, 0.02, NOSE - 0.24), Vector3(s * 0.26, 0.19, NOSE - 0.14), 0.042)
	_bar(Vector3(-0.30, 0.02, NOSE - 0.24), Vector3(0.30, 0.02, NOSE - 0.24), 0.042)
	add("Intake", "black")
	bx(Vector3(0, 0.045, NOSE + 0.08), Vector3(1.10, 0.05, 0.05))
	add("LightPod", "black")
	_pods()


func _sides() -> void:
	super()
	for s in [-1.0, 1.0]:   # Trittrohr und Lufteinlass vor dem Hinterrad
		var n := "L" if s < 0 else "R"
		_bar(Vector3(s * (W + 0.13), -0.38, -0.56), Vector3(s * (W + 0.13), -0.38, 0.48), 0.045)
		for z in [-0.40, 0.32]:
			_bar(Vector3(s * (W - 0.05), -0.32, z), Vector3(s * (W + 0.13), -0.38, z), 0.03)
		add("SideBar" + n, "grey")
		hexa(Vector3(s * (W - 0.02), 0.06, 0.40), Vector3(s * (W + 0.10), 0.06, 0.46), Vector3(s * (W + 0.10), 0.06, 0.74), Vector3(s * (W - 0.02), 0.06, 0.74),
			Vector3(s * (W - 0.08), 0.37, 0.44), Vector3(s * (W + 0.02), 0.35, 0.50), Vector3(s * (W + 0.02), 0.35, 0.74), Vector3(s * (W - 0.08), 0.37, 0.74))
		add("SideScoop" + n, "red")
		face([Vector3(s * (W + 0.005), 0.09, 0.404), Vector3(s * (W + 0.082), 0.09, 0.442), Vector3(s * (W + 0.008), 0.33, 0.478), Vector3(s * (W - 0.055), 0.34, 0.436)], Vector3(s * 0.4, 0.1, -1))
		add("SideScoopHole" + n, "black")


func _rear() -> void:
	bx(Vector3(0, 0.12, TAIL + 0.005), Vector3(1.50, 0.26, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		for x in [0.44, 0.63]:
			disc_z(Vector3(s * x, 0.14, TAIL + 0.03), 0.082, 10, 1.0)
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.29, 0.14, TAIL + 0.03), Vector3(0.06, 0.12, 0.02))
		add("ReverseLight" + n, "white")
	bx(Vector3(0, 0.13, TAIL + 0.03), Vector3(0.40, 0.10, 0.02))
	add("Plate", "yellow")
	wedge(0.80, 0.70, -0.38, -0.16, TAIL - 0.05, TAIL + 0.12, 0.04)
	add("BumperRear", "grey")
	bx(Vector3(0, -0.20, TAIL + 0.115), Vector3(1.30, 0.04, 0.03))
	add("BumperRearStrip", "black")
	wedge(0.58, 0.44, -0.50, -0.38, TAIL - 0.40, TAIL + 0.04, 0.03)
	add("Diffuser", "black")
	# Vier dicke Rohre, nach oben gestellt
	for x in [-0.28, -0.11, 0.11, 0.28]:
		_bar(Vector3(x, -0.12, TAIL - 0.02), Vector3(x * 1.1, 0.0, TAIL + 0.22), 0.066, 0.088)
	add("Exhaust", "rim", Vector3.ZERO)
	_high_wing(0.92, 0.86, 1.56)


func _wheels(parent: Node3D) -> void:
	super(parent)
	for c: Node3D in body.get_children():
		c.position.y += LIFT


func _build_extras() -> Error:
	return super()


func _own(n: Node, to: Node) -> void:
	if n == body and body.name == "Extras":   # Anbauteile sitzen genauso hoch wie das Auto
		for c in body.get_children():
			if not String(c.name).begins_with("F_") and not String(c.name).begins_with("B_"):
				(c as Node3D).position.y += LIFT
	super(n, to)


## Grobe Stollen auf dem Reifen
func _tire() -> ArrayMesh:
	ring(-0.11, 0.318, 0.11, 0.318, 16, Vector2(0, 1))
	for s in [-1.0, 1.0]:
		ring(s * 0.11, 0.318, s * 0.14, 0.298, 16, Vector2(s, 1))
		ring(s * 0.14, 0.298, s * 0.14, 0.235, 16, Vector2(s, 0))
		for k in 16:
			var a := TAU * (k + (0.0 if s < 0.0 else 0.5)) / 16.0
			var r := Vector3(0, cos(a), sin(a))
			var t := Vector3(0, -sin(a), cos(a))
			var i := Vector3(s * 0.012, 0, 0) + r * 0.312
			var o := Vector3(s * 0.145, 0, 0) + r * 0.300
			hexa(i - t * 0.030, i + t * 0.030, o + t * 0.034, o - t * 0.034,
				i - t * 0.022 + r * 0.020, i + t * 0.022 + r * 0.020, o + t * 0.026 + r * 0.026, o - t * 0.026 + r * 0.026)
	return build("tire")
