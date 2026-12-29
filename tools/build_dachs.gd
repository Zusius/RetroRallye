extends "res://tools/build_form.gd"
## Dachs (scenes/car/dachs.scn): lange, kantige Limousine mit Heckantrieb, mattschwarzer Haube und Chrom.
##   godot --headless --path . -s res://tools/build_dachs.gd


func _init() -> void:
	OUT = "res://scenes/car/dachs.scn"
	W = 0.77
	NOSE = -2.10
	TAIL = 2.02
	TOP = [Vector2(-2.08, 0.08), Vector2(-0.76, 0.145), Vector2(1.28, 0.165), Vector2(2.02, 0.14)]
	AXLES = [-1.38, 1.29]
	FLARES = [0.90, 0.92]
	TAPER = [0.04, 0.03]
	CAB_Y = [0.135, 0.63]
	CAB_X = [0.70, 0.58]
	CAB_FRONT = [-0.76, -0.34]
	CAB_REAR = [1.28, 0.94]
	RADIUS = 0.32
	TRACK = [0.72, 0.73]
	TIRE_WIDTH = [0.90, 0.90]
	SMOKE = Vector3(0, 0.16, -1.40)
	SIDE_TOP = 0.095
	ROOF_FROM = 0.10
	NUMBER = "41"
	DOOR = [-0.64, 0.42]
	NUMBER_Z = -0.12
	STRIPE = [-0.80, 0.80, 0.055, 0.045]
	PODS = [[-0.375, -0.02, 0.075, NOSE - 0.055], [-0.24, 0.155, 0.11, NOSE - 0.09], [0.24, 0.155, 0.11, NOSE - 0.09], [0.375, -0.02, 0.075, NOSE - 0.055]]
	MORE = [[-0.52, 0.155, 0.095, NOSE - 0.07], [0.52, 0.155, 0.095, NOSE - 0.07]]


func _cabin() -> void:
	_body_cabin([[-0.60, 0.38, -0.28, 0.38], [0.46, 1.16, 0.46, 0.88]], [0.14, 0.88])
	_vent(-0.24, 0.26)
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.50), Vector3(0.44, 0.012, 0.76))
	add("RoofStripe", "yellow")


func _front() -> void:
	# Die ganze Haube ist beim Dachs der "Streifen"
	_on_hood(-0.67, 0.67, NOSE + 0.05, -0.80, 0.006)
	add("HoodStripe", "yellow")
	bx(Vector3(0, 0.16, -1.22), Vector3(0.40, 0.05, 0.36))
	add("HoodScoop", "black")
	bx(Vector3(0, -0.02, NOSE - 0.005), Vector3(1.46, 0.20, 0.05))
	add("Grille", "black")
	for i in 3:
		bx(Vector3(0, -0.07 + i * 0.05, NOSE - 0.032), Vector3(0.50, 0.012, 0.012))
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		tube(Vector3(s * 0.60, -0.02, 0), 0.118, 0.10, NOSE + 0.02, NOSE - 0.06, 12)
		add("HeadRing" + n, "grey")
		disc_z(Vector3(s * 0.60, -0.02, NOSE - 0.045), 0.103, 12, -1.0)
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.745, 0.0, NOSE + 0.19), Vector3(0.05, 0.06, 0.11))
		add("Indicator" + n, "orange")
	wedge(0.80, 0.76, -0.24, -0.14, NOSE + 0.06, NOSE - 0.11, 0.03)
	add("BumperFront", "grey")
	bx(Vector3(0, -0.19, NOSE - 0.105), Vector3(1.50, 0.03, 0.03))
	add("BumperStrip", "black")
	wedge(0.74, 0.66, -0.38, -0.25, NOSE + 0.10, NOSE - 0.05, 0.03)
	add("Splitter", "black")
	bx(Vector3(0, 0.07, NOSE - 0.03), Vector3(0.74, 0.03, 0.05))
	add("LightPod", "black")
	_pods()


func _rear() -> void:
	bx(Vector3(0, 0.0, TAIL + 0.005), Vector3(1.44, 0.18, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		bx(Vector3(s * 0.60, 0.0, TAIL + 0.03), Vector3(0.22, 0.13, 0.03))
		add("Taillight" + n, "tail")
		bx(Vector3(s * 0.44, 0.0, TAIL + 0.03), Vector3(0.07, 0.13, 0.03))
		add("ReverseLight" + n, "orange")
	bx(Vector3(0, 0.0, TAIL + 0.03), Vector3(0.46, 0.11, 0.02))
	add("Plate", "yellow")
	wedge(0.80, 0.76, -0.24, -0.14, TAIL - 0.05, TAIL + 0.11, 0.03)
	add("BumperRear", "grey")
	bx(Vector3(0, -0.19, TAIL + 0.105), Vector3(1.50, 0.03, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.31, TAIL - 0.02), Vector3(1.20, 0.10, 0.12))
	add("Diffuser", "black")
	tube(Vector3(0.50, -0.33, 0), 0.06, 0.042, TAIL - 0.08, TAIL + 0.17, 10)
	add("Exhaust", "grey")
	_high_wing(0.56, 0.74, 1.64)
