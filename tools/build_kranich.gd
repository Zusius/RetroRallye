extends "res://tools/build_form.gd"
## Kranich, im Spiel Kazami GT28 (scenes/car/kranich.scn): JDM-Coupé mit schmalen Scheinwerfern, großer Haubenhutze,
## breiten Backen, hohem Flügel und einem Auspuff wie ein Eimer.
##   godot --headless --path . -s res://tools/build_kranich.gd


func _init() -> void:
	OUT = "res://scenes/car/kranich.scn"
	W = 0.83
	NOSE = -2.00
	TAIL = 1.94
	TOP = [Vector2(-1.98, 0.0), Vector2(-0.92, 0.15), Vector2(1.34, 0.20), Vector2(1.94, 0.19)]
	AXLES = [-1.30, 1.24]
	FLARES = [0.94, 0.97]
	TAPER = [0.10, 0.04]
	CAB_Y = [0.14, 0.59]
	CAB_X = [0.75, 0.57]
	CAB_FRONT = [-0.98, -0.26]
	CAB_REAR = [1.54, 0.88]
	RADIUS = 0.34
	TRACK = [0.79, 0.81]
	TIRE_WIDTH = [1.0, 1.08]
	SMOKE = Vector3(0, 0.20, -1.35)
	SIDE_TOP = 0.09
	ROOF_FROM = 0.12
	NUMBER = "99"
	DOOR = [-0.66, 0.24]
	NUMBER_Z = -0.17
	STRIPE = [-0.80, 0.70, 0.05, 0.05]
	# Vier Nebellampen in der Schürze statt Töpfe vor der Haube
	PODS = [[-0.60, -0.275, 0.062, NOSE - 0.165], [-0.445, -0.275, 0.062, NOSE - 0.165], [0.445, -0.275, 0.062, NOSE - 0.165], [0.60, -0.275, 0.062, NOSE - 0.165]]
	MORE = [[-0.40, 0.12, 0.095, NOSE - 0.03], [0.40, 0.12, 0.095, NOSE - 0.03]]


func _cabin() -> void:
	_body_cabin([[-0.80, 0.30, -0.18, 0.30], [0.38, 1.24, 0.38, 0.84]], [0.12, 0.90], 0.07)
	_vent(-0.14, 0.26)
	bx(Vector3(0, CAB_Y[1] + 0.004, 0.70), Vector3(1.02, 0.012, 0.11))
	add("RoofStripe", "yellow")


func _front() -> void:
	_on_hood(-0.70, 0.70, NOSE + 0.13, NOSE + 0.20, 0.006)
	add("HoodStripe", "yellow")
	hexa(Vector3(-0.30, 0.05, -1.52), Vector3(0.30, 0.05, -1.52), Vector3(0.33, 0.13, -1.02), Vector3(-0.33, 0.13, -1.02),
		Vector3(-0.27, 0.205, -1.44), Vector3(0.27, 0.205, -1.44), Vector3(0.30, 0.175, -1.02), Vector3(-0.30, 0.175, -1.02))
	add("HoodBulge", "red")
	face([Vector3(-0.255, 0.095, -1.514), Vector3(0.255, 0.095, -1.514), Vector3(0.24, 0.19, -1.462), Vector3(-0.24, 0.19, -1.462)], Vector3(0, 0.3, -1))
	add("HoodScoop", "black")
	for s in [-1.0, 1.0]:
		_on_hood(s * 0.42, s * 0.62, -1.60, -1.26, 0.007)
		add("HoodVent" + ("L" if s < 0 else "R"), "black")
	bx(Vector3(0, -0.085, NOSE - 0.01), Vector3(0.62, 0.075, 0.05))
	add("Grille", "black")
	bx(Vector3(0, -0.085, NOSE - 0.037), Vector3(0.56, 0.012, 0.012))
	disc_z(Vector3(0, -0.085, NOSE - 0.046), 0.032, 10, -1.0)
	add("GrilleSlats", "grey")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		hexa(Vector3(s * 0.33, -0.125, NOSE - 0.03), Vector3(s * 0.70, -0.110, NOSE + 0.01), Vector3(s * 0.72, -0.110, NOSE + 0.12), Vector3(s * 0.33, -0.125, NOSE + 0.12),
			Vector3(s * 0.33, -0.060, NOSE - 0.025), Vector3(s * 0.70, -0.005, NOSE + 0.02), Vector3(s * 0.72, 0.008, NOSE + 0.15), Vector3(s * 0.33, -0.040, NOSE + 0.12))
		add("Headlight" + n, "lamp")
		bx(Vector3(s * 0.735, -0.055, NOSE + 0.20), Vector3(0.05, 0.05, 0.12))
		add("Indicator" + n, "orange")
	wedge(0.84, 0.70, -0.39, -0.145, NOSE + 0.10, NOSE - 0.12, 0.05)
	add("BumperFront", "red")
	bx(Vector3(0, -0.275, NOSE - 0.115), Vector3(0.68, 0.15, 0.03))
	for i in 5:
		bx(Vector3(s_x(i), -0.275, NOSE - 0.128), Vector3(0.012, 0.13, 0.012))
	add("Intake", "black")
	bx(Vector3(0, -0.165, NOSE - 0.118), Vector3(1.30, 0.02, 0.02))
	add("BumperStrip", "black")
	bx(Vector3(0, -0.405, NOSE - 0.06), Vector3(1.60, 0.028, 0.30))
	add("Splitter", "black")
	for s in [-1.0, 1.0]:
		bx(Vector3(s * 0.525, -0.275, NOSE - 0.105), Vector3(0.33, 0.165, 0.05))
	add("LightPod", "black")
	_pods()


static func s_x(i: int) -> float:
	return -0.24 + i * 0.12


## Zwei schräge Balken hinter der Tür, der zweite in Pink gehört zum Streifen-Design der Garage (D_streifen_…)
func _sides() -> void:
	super()
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		body.get_node("SideStripe" + n).free()
		body.get_node("Skirt" + n).free()
		var tri := [Vector2(0.64, -0.28), Vector2(0.79, -0.28), Vector2(0.80, 0.12), Vector2(0.46, 0.12)]
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			face([_wall(s, tri[t[0]], -0.008), _wall(s, tri[t[1]], -0.008), _wall(s, tri[t[2]], -0.008)], Vector3(s, 0, 0))
		add("SideStripe" + n, "yellow")
		hexa(Vector3(s * 0.80, -0.37, -0.86), Vector3(s * 0.90, -0.37, -0.86), Vector3(s * 0.93, -0.37, 0.80), Vector3(s * 0.80, -0.37, 0.80),
			Vector3(s * 0.80, -0.27, -0.86), Vector3(s * 0.86, -0.29, -0.86), Vector3(s * 0.88, -0.28, 0.80), Vector3(s * 0.80, -0.26, 0.80))
		add("Skirt" + n, "red")


func _own_designs() -> void:
	_side_poly([Vector2(0.38, -0.28), Vector2(0.58, -0.28), Vector2(0.40, 0.12), Vector2(0.20, 0.12)], 0.0085)
	add("D_streifen_0", "xpink", Vector3.ZERO)


func _rear() -> void:
	bx(Vector3(0, 0.055, TAIL + 0.005), Vector3(1.50, 0.17, 0.04))
	add("RearPanel", "black")
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		for x: float in [0.62, 0.42]:   # vier runde Rückleuchten
			disc_z(Vector3(s * x, 0.055, TAIL + 0.035), 0.078, 12, 1.0)
		add("Taillight" + n, "tail")
		disc_z(Vector3(s * 0.42, 0.055, TAIL + 0.038), 0.030, 10, 1.0)
		add("ReverseLight" + n, "white")
	bx(Vector3(0, -0.115, TAIL + 0.105), Vector3(0.44, 0.095, 0.02))
	add("Plate", "yellow")
	wedge(0.84, 0.74, -0.36, -0.05, TAIL - 0.05, TAIL + 0.10, 0.05)
	add("BumperRear", "red")
	bx(Vector3(0, -0.20, TAIL + 0.095), Vector3(1.44, 0.02, 0.03))
	add("BumperRearStrip", "black")
	bx(Vector3(0, -0.36, TAIL + 0.04), Vector3(1.04, 0.08, 0.20))
	for i in 4:
		bx(Vector3(-0.36 + i * 0.24, -0.37, TAIL + 0.13), Vector3(0.02, 0.10, 0.10))
	add("Diffuser", "black")
	tube(Vector3(0.55, -0.32, 0), 0.090, 0.070, TAIL - 0.08, TAIL + 0.20, 12)
	add("Exhaust", "grey")
	_gt_wing(0.55, 0.80, 1.62)


## Hoher Flügel in Wagenfarbe auf zwei geschwungenen Stützen
func _gt_wing(y: float, half: float, z: float) -> void:
	for s in [-1.0, 1.0]:
		var n := "L" if s < 0 else "R"
		var x: float = s * 0.52
		var b := _top(z) - 0.02
		hexa(Vector3(x - 0.022, b, z - 0.06), Vector3(x + 0.022, b, z - 0.06), Vector3(x + 0.022, b, z + 0.20), Vector3(x - 0.022, b, z + 0.20),
			Vector3(x - 0.022, y + 0.01, z + 0.08), Vector3(x + 0.022, y + 0.01, z + 0.08), Vector3(x + 0.022, y + 0.03, z + 0.30), Vector3(x - 0.022, y + 0.03, z + 0.30))
		add("WingPost" + n, "red")
		hexa(Vector3(s * half, y - 0.06, z + 0.02), Vector3(s * (half + 0.025), y - 0.06, z + 0.02), Vector3(s * (half + 0.025), y - 0.04, z + 0.42), Vector3(s * half, y - 0.04, z + 0.42),
			Vector3(s * half, y + 0.08, z - 0.02), Vector3(s * (half + 0.025), y + 0.08, z - 0.02), Vector3(s * (half + 0.025), y + 0.15, z + 0.44), Vector3(s * half, y + 0.15, z + 0.44))
		add("WingEnd" + n, "red")
	hexa(Vector3(-half, y, z), Vector3(half, y, z), Vector3(half, y + 0.045, z + 0.38), Vector3(-half, y + 0.045, z + 0.38),
		Vector3(-half, y + 0.028, z), Vector3(half, y + 0.028, z), Vector3(half, y + 0.095, z + 0.38), Vector3(-half, y + 0.095, z + 0.38))
	add("Wing", "red")
