extends "res://tools/build_form.gd"
## Warneck D36 (scenes/car/d36.scn), das Auto des Drift-Modus: kantiges Coupé der Neunziger, tief, mit angeschraubtem
## Breitbau und Class-2-Spoiler.
##   godot --headless --path . -s res://tools/build_d36.gd


func _init() -> void:
	OUT = "res://scenes/car/d36.scn"
	W = 0.81
	NOSE = -1.98
	TAIL = 1.94
	TOP = [Vector2(-1.96, 0.035), Vector2(-0.80, 0.125), Vector2(1.36, 0.17), Vector2(1.94, 0.175)]
	AXLES = [-1.32, 1.22]
	FLARES = [1.00, 1.03]
	TAPER = [0.06, 0.03]
	CAB_Y = [0.12, 0.545]
	CAB_X = [0.74, 0.57]
	CAB_FRONT = [-0.80, -0.16]
	CAB_REAR = [1.38, 0.90]
	RADIUS = 0.335
	TRACK = [0.86, 0.87]
	TIRE_WIDTH = [1.0, 1.18]
	SMOKE = Vector3(0, 0.15, -1.35)
	LIP = [Vector2(-0.47, FLOOR), Vector2(-0.47, -0.16), Vector2(-0.29, 0.06), Vector2(0.29, 0.06), Vector2(0.47, -0.16), Vector2(0.47, FLOOR)]
	SIDE_TOP = 0.08
	ROOF_FROM = 0.12
	NUMBER = "36"
	DOOR = [-0.56, 0.44]
	NUMBER_Z = -0.08
	STRIPE = [-0.80, 0.70, 0.045, 0.03]
	PODS = [[-0.60, -0.285, 0.055, NOSE - 0.165], [-0.46, -0.285, 0.055, NOSE - 0.165], [0.46, -0.285, 0.055, NOSE - 0.165], [0.60, -0.285, 0.055, NOSE - 0.165]]
	MORE = [[-0.13, 0.12, 0.085, NOSE - 0.02], [0.13, 0.12, 0.085, NOSE - 0.02]]


func _cabin() -> void:
	_body_cabin([[-0.61, 0.40, -0.07, 0.40], [0.49, 1.14, 0.49, 0.86]], [0.12, 0.90], 0.07)
	_vent(-0.04, 0.22)
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.55), Vector3(0.34, 0.012, 0.62))
	add("RoofStripe", "yellow")


func _flares() -> void:
	super()
	for ax in 2:   # Schrauben auf den angesetzten Backen
		for s in [-1.0, 1.0]:
			for k in 6:
				var a := _flare_edge(s, ax, k)
				for t: float in ([0.0, 0.5] if k < 5 else [0.0]):
					var p := a.lerp(_flare_edge(s, ax, mini(k + 1, 5)), t)
					if p.y > -0.30:
						bx(p, Vector3(0.022, 0.022, 0.022))
	add("FlareBolts", "black", Vector3.ZERO)


func _flare_edge(s: float, ax: int, k: int) -> Vector3:
	var z: float = AXLES[ax]
	var l := v(s * FLARES[ax], LIP[k] + Vector2(z, 0))
	var b: Vector2 = BLEND[k] + Vector2(z, 0)
	if k == 2 or k == 3:
		b.y = _top(b.x) - 0.004
	return l.lerp(_wall(s, b, 0.055 if k in [2, 3] else 0.0), 0.55) + Vector3(s * 0.004, 0.004, 0)


func _front() -> void:
	_on_hood(-0.17, 0.17, NOSE + 0.06, -0.86, 0.006)
	add("HoodStripe", "yellow")
	for s in [-1.0, 1.0]:
		for i in 3:
			_on_hood(s * 0.30, s * 0.56, -1.44 + i * 0.12, -1.38 + i * 0.12, 0.008)
		add("HoodVent" + ("L" if s < 0 else "R"), "black")
	bx(Vector3(0, -0.055, NOSE - 0.005), Vector3(1.46, 0.135, 0.05))
	add("Grille", "black")
	for i in 3:   # drei schmale Lamellen, eigenes Gesicht
		bx(Vector3(0, -0.095 + i * 0.04, NOSE - 0.034), Vector3(0.44, 0.014, 0.012))
	bx(Vector3(0, -0.055, NOSE - 0.036), Vector3(0.05, 0.10, 0.014))
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:   # Doppelscheinwerfer hinter Glas
		var n := "L" if s < 0 else "R"
		for x: float in [0.33, 0.51]:
			disc_z(Vector3(s * x, -0.055, NOSE - 0.040), 0.062, 12, -1.0)
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.675, -0.055, NOSE - 0.005), Vector3(0.12, 0.115, 0.07))
		add("Indicator" + n, "orange")
	wedge(0.86, 0.72, -0.40, -0.125, NOSE + 0.10, NOSE - 0.13, 0.04)
	add("BumperFront", "red")
	bx(Vector3(0, -0.285, NOSE - 0.125), Vector3(0.72, 0.15, 0.03))
	bx(Vector3(0, -0.285, NOSE - 0.146), Vector3(0.62, 0.10, 0.012))
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.53, -0.285, NOSE - 0.115), Vector3(0.30, 0.14, 0.05))
	add("Intake", "black")
	bx(Vector3(0, -0.15, NOSE - 0.128), Vector3(1.34, 0.022, 0.02))
	add("BumperStrip", "black")
	bx(Vector3(0, -0.415, NOSE - 0.08), Vector3(1.66, 0.026, 0.34))
	for s in [-1.0, 1.0]:   # hochgezogene Ecken der Class-2-Lippe
		hexa(Vector3(s * 0.70, -0.415, NOSE - 0.20), Vector3(s * 0.86, -0.415, NOSE - 0.12), Vector3(s * 0.90, -0.415, NOSE + 0.08), Vector3(s * 0.74, -0.415, NOSE + 0.08),
			Vector3(s * 0.70, -0.385, NOSE - 0.20), Vector3(s * 0.87, -0.30, NOSE - 0.12), Vector3(s * 0.91, -0.27, NOSE + 0.08), Vector3(s * 0.74, -0.385, NOSE + 0.08))
	add("Splitter", "black", Vector3(0, -0.4, NOSE))
	bx(Vector3(0, -0.135, NOSE - 0.10), Vector3(0.30, 0.02, 0.03))
	add("LightPod", "black")
	_pods()


func _sides() -> void:
	super()
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		body.get_node("Skirt" + n).free()
		hexa(Vector3(s * 0.79, -0.385, -0.88), Vector3(s * 0.94, -0.385, -0.88), Vector3(s * 0.97, -0.385, 0.78), Vector3(s * 0.79, -0.385, 0.78),
			Vector3(s * 0.79, -0.27, -0.88), Vector3(s * 0.85, -0.29, -0.88), Vector3(s * 0.88, -0.27, 0.78), Vector3(s * 0.79, -0.25, 0.78))
		add("Skirt" + n, "red")


func _own_designs() -> void:
	_side_poly([Vector2(0.56, -0.28), Vector2(0.71, -0.28), Vector2(0.63, 0.03), Vector2(0.48, 0.03)], 0.0085)
	add("D_streifen_0", "xpink", Vector3.ZERO)


func _rear() -> void:
	bx(Vector3(0, 0.045, TAIL + 0.005), Vector3(1.50, 0.155, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.57, 0.062, TAIL + 0.03), Vector3(0.34, 0.085, 0.03))
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.57, 0.0, TAIL + 0.03), Vector3(0.34, 0.035, 0.03))
		add("ReverseLight" + n, "orange")
	bx(Vector3(0, 0.04, TAIL + 0.03), Vector3(0.44, 0.10, 0.02))
	add("Plate", "yellow")
	wedge(0.86, 0.76, -0.38, -0.045, TAIL - 0.05, TAIL + 0.12, 0.05)
	add("BumperRear", "red")
	bx(Vector3(0, -0.13, TAIL + 0.115), Vector3(1.46, 0.022, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.37, TAIL + 0.06), Vector3(1.02, 0.09, 0.22))
	for i in 5:
		bx(Vector3(-0.40 + i * 0.20, -0.38, TAIL + 0.16), Vector3(0.018, 0.11, 0.12))
	add("Diffuser", "black")
	tube(Vector3(-0.56, -0.33, 0), 0.085, 0.066, TAIL - 0.08, TAIL + 0.23, 12)
	add("Exhaust", "grey")
	_class2()


## Class-2-Spoiler: flacher Sockel auf dem Kofferraum, darauf ein verstellbares Blatt mit kleinen Endscheiben
func _class2() -> void:
	var y := _top(1.70)
	var z := 1.56
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		hexa(Vector3(s * 0.62, y - 0.02, z), Vector3(s * 0.73, y - 0.02, z), Vector3(s * 0.73, y - 0.02, z + 0.34), Vector3(s * 0.62, y - 0.02, z + 0.34),
			Vector3(s * 0.635, y + 0.12, z + 0.08), Vector3(s * 0.70, y + 0.12, z + 0.08), Vector3(s * 0.70, y + 0.14, z + 0.40), Vector3(s * 0.635, y + 0.14, z + 0.40))
		add("WingPost" + n, "red")
		hexa(Vector3(s * 0.74, y + 0.085, z + 0.02), Vector3(s * 0.765, y + 0.085, z + 0.02), Vector3(s * 0.765, y + 0.085, z + 0.46), Vector3(s * 0.74, y + 0.085, z + 0.46),
			Vector3(s * 0.74, y + 0.18, z + 0.06), Vector3(s * 0.765, y + 0.18, z + 0.06), Vector3(s * 0.765, y + 0.30, z + 0.48), Vector3(s * 0.74, y + 0.30, z + 0.48))
		add("WingEnd" + n, "black")
	hexa(Vector3(-0.74, y + 0.115, z + 0.04), Vector3(0.74, y + 0.115, z + 0.04), Vector3(0.74, y + 0.135, z + 0.34), Vector3(-0.74, y + 0.135, z + 0.34),
		Vector3(-0.74, y + 0.140, z + 0.04), Vector3(0.74, y + 0.140, z + 0.04), Vector3(0.74, y + 0.175, z + 0.34), Vector3(-0.74, y + 0.175, z + 0.34))
	hexa(Vector3(-0.74, y + 0.185, z + 0.30), Vector3(0.74, y + 0.185, z + 0.30), Vector3(0.74, y + 0.265, z + 0.45), Vector3(-0.74, y + 0.265, z + 0.45),
		Vector3(-0.74, y + 0.205, z + 0.29), Vector3(0.74, y + 0.205, z + 0.29), Vector3(0.74, y + 0.290, z + 0.44), Vector3(-0.74, y + 0.290, z + 0.44))
	add("Wing", "red")
