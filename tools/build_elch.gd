extends "res://tools/build_form.gd"
## Elch, im Spiel Skarvik 770 T (scenes/car/elch.scn): tiefer, langer Kombi wie ein Tourenwagen. Haubenhutze,
## Schürze mit Ladeluftkühler, Dachreling, Dachspoiler und Rückleuchten, die an der Säule nach oben laufen.
##   godot --headless --path . -s res://tools/build_elch.gd


func _init() -> void:
	OUT = "res://scenes/car/elch.scn"
	W = 0.82
	NOSE = -2.08
	TAIL = 2.08
	TOP = [Vector2(-2.06, 0.055), Vector2(-0.92, 0.135), Vector2(1.50, 0.165), Vector2(2.08, 0.16)]
	AXLES = [-1.34, 1.29]
	FLARES = [0.94, 0.96]
	TAPER = [0.06, 0.0]
	CAB_Y = [0.13, 0.585]
	CAB_X = [0.74, 0.61]
	CAB_FRONT = [-0.94, -0.42]
	CAB_REAR = [2.05, 1.72]
	RADIUS = 0.34
	TRACK = [0.79, 0.80]
	TIRE_WIDTH = [1.0, 1.0]
	SMOKE = Vector3(0, 0.15, -1.42)
	SIDE_TOP = 0.10
	ROOF_FROM = 0.02
	NUMBER = "58"
	NUMBER_Z = -0.27
	HATCH = true
	DOOR = [-0.72, 0.14]
	STRIPE = [-0.82, 0.78, 0.055, 0.05]
	PODS = [[-0.38, -0.03, 0.09, NOSE - 0.115], [-0.13, -0.03, 0.09, NOSE - 0.115], [0.13, -0.03, 0.09, NOSE - 0.115], [0.38, -0.03, 0.09, NOSE - 0.115]]
	MORE = [[-0.13, 0.17, 0.085, NOSE - 0.07], [0.13, 0.17, 0.085, NOSE - 0.07]]


func _cabin() -> void:
	_body_cabin([[-0.77, 0.10, -0.36, 0.10], [0.18, 0.94, 0.18, 0.94], [1.02, 1.86, 1.02, 1.61]], [0.14, 0.88])
	_vent(-0.30, 0.28)
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.84), Vector3(0.46, 0.012, 1.56))
	add("RoofStripe", "yellow")
	for s in [-1.0, 1.0]:   # Dachreling
		bx(Vector3(s * (CAB_X[1] - 0.05), CAB_Y[1] + 0.045, 0.72), Vector3(0.03, 0.025, 1.75))
		for z: float in [-0.12, 0.72, 1.55]:
			bx(Vector3(s * (CAB_X[1] - 0.05), CAB_Y[1] + 0.02, z), Vector3(0.03, 0.05, 0.06))
	add("RoofRails", "black", Vector3.ZERO)


func _front() -> void:
	for s in [-1.0, 1.0]:
		_on_hood(s * 0.36, s * 0.50, NOSE + 0.05, -0.99, 0.006)
	add("HoodStripe", "yellow")
	hexa(Vector3(-0.26, 0.08, -1.50), Vector3(0.26, 0.08, -1.50), Vector3(0.28, 0.12, -1.06), Vector3(-0.28, 0.12, -1.06),
		Vector3(-0.23, 0.18, -1.44), Vector3(0.23, 0.18, -1.44), Vector3(0.26, 0.155, -1.06), Vector3(-0.26, 0.155, -1.06))
	add("HoodBulge", "red")
	face([Vector3(-0.22, 0.105, -1.496), Vector3(0.22, 0.105, -1.496), Vector3(0.205, 0.165, -1.460), Vector3(-0.205, 0.165, -1.460)], Vector3(0, 0.3, -1))
	add("HoodScoop", "black")
	bx(Vector3(0, -0.045, NOSE - 0.005), Vector3(1.50, 0.16, 0.05))
	add("Grille", "black")
	bx(Vector3(0, 0.040, NOSE - 0.03), Vector3(0.62, 0.018, 0.03))
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.30, -0.045, NOSE - 0.03), Vector3(0.018, 0.17, 0.03))
	hexa(Vector3(-0.29, -0.118, NOSE - 0.040), Vector3(-0.25, -0.118, NOSE - 0.040), Vector3(-0.25, -0.118, NOSE - 0.030), Vector3(-0.29, -0.118, NOSE - 0.030),
		Vector3(0.25, 0.028, NOSE - 0.040), Vector3(0.29, 0.028, NOSE - 0.040), Vector3(0.29, 0.028, NOSE - 0.030), Vector3(0.25, 0.028, NOSE - 0.030))   # Schrägstrich im Grill
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.515, -0.045, NOSE - 0.035), Vector3(0.36, 0.115, 0.03))
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.728, -0.045, NOSE + 0.01), Vector3(0.05, 0.115, 0.09))
		add("Indicator" + n, "orange")
	wedge(0.84, 0.74, -0.39, -0.13, NOSE + 0.08, NOSE - 0.12, 0.04)
	add("BumperFront", "red")
	bx(Vector3(0, -0.29, NOSE - 0.115), Vector3(0.84, 0.11, 0.03))
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.59, -0.29, NOSE - 0.105), Vector3(0.18, 0.09, 0.03))
	add("Intake", "black")
	bx(Vector3(0, -0.165, NOSE - 0.115), Vector3(1.46, 0.03, 0.03))
	add("BumperStrip", "black")
	bx(Vector3(0, -0.40, NOSE - 0.05), Vector3(1.62, 0.03, 0.28))
	add("Splitter", "black")
	bx(Vector3(0, -0.125, NOSE - 0.09), Vector3(0.98, 0.03, 0.05))
	add("LightPod", "black")
	_pods()


func _sides() -> void:
	super()
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * (W + 0.006), -0.115, 0.82), Vector3(0.012, 0.33, 0.028))
		add("RearDoor" + n, "seam")
		bx(Vector3(s * (W + 0.014), -0.045, 0.71), Vector3(0.02, 0.03, 0.12))
		add("RearHandle" + n, "black")


func _rear() -> void:
	bx(Vector3(0, -0.02, TAIL + 0.005), Vector3(1.10, 0.14, 0.03))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:   # hohe Leuchten, ziehen sich an der Säule nach oben
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.70, 0.01, TAIL + 0.02), Vector3(0.17, 0.25, 0.04))
		var a := _cab(s, 0.05, 1)
		var b := _cab(s, 0.80, 1)
		var o := Vector3(0, 0.02, 0.028)
		face([a + o, a + o - Vector3(s * 0.10, 0, 0), b + o - Vector3(s * 0.075, 0, 0), b + o], Vector3(0, 0.4, 1))
		add("Taillight" + n, "tail", Vector3(s * 0.70, 0.01, TAIL + 0.02))
		bx(Vector3(s * 0.70, -0.055, TAIL + 0.035), Vector3(0.14, 0.05, 0.02))
		add("ReverseLight" + n, "white")
	bx(Vector3(0, -0.02, TAIL + 0.03), Vector3(0.50, 0.11, 0.02))
	add("Plate", "yellow")
	wedge(0.84, 0.76, -0.36, -0.12, TAIL - 0.06, TAIL + 0.11, 0.04)
	add("BumperRear", "red")
	bx(Vector3(0, -0.155, TAIL + 0.105), Vector3(1.50, 0.03, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.36, TAIL + 0.03), Vector3(1.10, 0.07, 0.18))
	add("Diffuser", "black")
	for x: float in [0.40, 0.54]:
		tube(Vector3(x, -0.355, 0), 0.055, 0.04, TAIL - 0.08, TAIL + 0.19, 10)
	add("Exhaust", "grey")
	_roof_wing()
