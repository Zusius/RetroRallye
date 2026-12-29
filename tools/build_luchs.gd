extends "res://tools/build_form.gd"
## Luchs (scenes/car/luchs.scn): flacher Keil mit Mittelmotor. Hinter der Kabine liegt der Motordeckel
## mit Lamellen zwischen zwei Streben; im Service klappt er auf statt der Haube.
##   godot --headless --path . -s res://tools/build_luchs.gd


func _init() -> void:
	OUT = "res://scenes/car/luchs.scn"
	W = 0.82
	NOSE = -1.78
	TAIL = 1.66
	TOP = [Vector2(-1.76, -0.09), Vector2(-1.42, 0.08), Vector2(-0.84, 0.12), Vector2(0.46, 0.21), Vector2(1.30, 0.23), Vector2(1.66, 0.22)]
	AXLES = [-1.10, 1.06]
	FLARES = [0.92, 1.00]
	TAPER = [0.14, 0.02]
	CAB_Y = [0.08, 0.53]
	CAB_X = [0.76, 0.54]
	CAB_FRONT = [-0.98, -0.20]
	CAB_REAR = [0.76, 0.44]
	RADIUS = 0.33
	TRACK = [0.75, 0.80]
	TIRE_WIDTH = [0.92, 1.05]
	SMOKE = Vector3(0, 0.36, 1.10)
	SIDE_TOP = 0.07
	ROOF_FROM = -0.02
	NUMBER = "3"
	DOOR = [-0.48, 0.38]
	NUMBER_Z = -0.07
	STRIPE = [-0.60, 0.56, 0.05, 0.05]
	for x in [-0.39, -0.13, 0.13, 0.39]:
		PODS.append([x, 0.05, 0.095, NOSE - 0.02])
	MORE = [[-0.13, 0.25, 0.085, NOSE + 0.10], [0.13, 0.25, 0.085, NOSE + 0.10]]


func _cabin() -> void:
	_body_cabin([[-0.84, 0.30, -0.16, 0.30]], [0.42, 0.90], 0.05)
	_vent(-0.18, 0.15)
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.20), Vector3(0.40, 0.012, 0.40))
	add("RoofStripe", "yellow")
	# Motordeckel und Streben
	for i in 6:
		bx(Vector3(0, 0.25 + (5 - i) * 0.018, 0.82 + i * 0.105), Vector3(1.02, 0.018, 0.085))
	add("EngineCover", "black")
	for s in [-1.0, 1.0]:
		hexa(Vector3(s * 0.58, 0.18, 0.60), Vector3(s * 0.69, 0.18, 0.60), Vector3(s * 0.69, 0.21, 1.46), Vector3(s * 0.58, 0.21, 1.46),
			Vector3(s * 0.47, 0.50, 0.45), Vector3(s * 0.53, 0.50, 0.45), Vector3(s * 0.66, 0.25, 1.46), Vector3(s * 0.58, 0.25, 1.46))
	add("Buttress", "red", Vector3.ZERO)


func _front() -> void:
	_on_hood(-0.60, 0.60, -1.40, -1.01, 0.006)
	add("HoodStripe", "yellow")
	for s in [-1.0, 1.0]:
		for i in 4:
			_on_hood(s * 0.20, s * 0.50, -1.36 + i * 0.09, -1.32 + i * 0.09, 0.012)
		add("HoodVent" + ("L" if s < 0 else "R"), "grey")
	bx(Vector3(0, -0.19, NOSE - 0.005), Vector3(1.30, 0.08, 0.04))
	add("Grille", "black")
	bx(Vector3(0, -0.19, NOSE - 0.03), Vector3(0.62, 0.012, 0.012))
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.47, -0.19, NOSE - 0.025), Vector3(0.22, 0.06, 0.03))
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.615, -0.19, NOSE - 0.025), Vector3(0.05, 0.06, 0.03))
		add("Indicator" + n, "orange")
	wedge(0.72, 0.65, -0.38, -0.24, NOSE + 0.08, NOSE - 0.09, 0.03)
	add("BumperFront", "red")
	bx(Vector3(0, -0.31, NOSE - 0.085), Vector3(0.70, 0.06, 0.03))
	add("Intake", "black")
	bx(Vector3(0, -0.39, NOSE - 0.02), Vector3(1.40, 0.03, 0.26))
	add("Splitter", "black")
	bx(Vector3(0, -0.075, NOSE + 0.045), Vector3(0.98, 0.03, 0.05))
	add("LightPod", "black")
	_pods()


func _rear() -> void:
	bx(Vector3(0, 0.02, TAIL + 0.005), Vector3(1.50, 0.20, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		for x in [0.42, 0.60]:
			disc_z(Vector3(s * x, 0.03, TAIL + 0.03), 0.075, 10, 1.0)
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.28, 0.03, TAIL + 0.03), Vector3(0.05, 0.10, 0.02))
		add("ReverseLight" + n, "white")
	bx(Vector3(0, 0.02, TAIL + 0.03), Vector3(0.40, 0.10, 0.02))
	add("Plate", "yellow")
	wedge(0.80, 0.74, -0.34, -0.12, TAIL - 0.05, TAIL + 0.07, 0.03)
	add("BumperRear", "red")
	bx(Vector3(0, -0.15, TAIL + 0.065), Vector3(1.48, 0.035, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.36, TAIL - 0.02), Vector3(1.20, 0.05, 0.16))
	add("Diffuser", "black")
	for x in [-0.30, -0.17, 0.17, 0.30]:
		tube(Vector3(x, -0.31, 0), 0.05, 0.036, TAIL - 0.08, TAIL + 0.15, 8)
	add("Exhaust", "grey")
	_high_wing(0.60, 0.80, 1.40)


## Windabweiser hinten auf dem Dach, gehört zum Bürzel (tools/build_extras.gd)
func _roof_blade() -> void:
	var y: float = CAB_Y[1] + 0.05
	hexa(Vector3(-0.50, y, 0.28), Vector3(0.50, y, 0.28), Vector3(0.50, y + 0.04, 0.56), Vector3(-0.50, y + 0.04, 0.56),
		Vector3(-0.50, y + 0.02, 0.28), Vector3(0.50, y + 0.02, 0.28), Vector3(0.50, y + 0.065, 0.56), Vector3(-0.50, y + 0.065, 0.56))
	add("W_bürzel_1", "yellow")
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.40, y - 0.01, 0.40), Vector3(0.04, 0.10, 0.10))
	add("W_bürzel_2", "black", Vector3.ZERO)
