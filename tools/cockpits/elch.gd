extends "res://tools/cockpits/kit.gd"
## Elch (Skarvik 770 T): langer Kombi, man sitzt aufrecht hinter einem großen, sachlichen Brett


func rooms() -> Dictionary:
	return {"elch": _kombi, "elch_b": _touren}


## Familienkombi mit Käfig: hellgraues Brett in einem Zug, grüne Nähte, Mittelkonsole mit großen Drehreglern,
## Thermoskanne, Kinderzeichnung auf der Klappe, Elch mit Wackelkopf und eine Schneebürste
func _kombi() -> void:
	const SLATE := "4a525c"
	const DEEP := "262b31"
	const GREEN := "2f8a55"
	const LIGHT := "8f99a5"
	const ALU := "b4bac4"
	info = {"eye": Vector3(-0.35, 0.55, 0.12), "fov": 62.0, "badge": "58", "mirror": Vector3(0, 0.95, 2.45), "radio": "9fe8c0", "radio_face": "1a1e22",
		"dial": {"mark": "eef2f4", "num": "eef2f4", "face": "14181b", "rim": "8f99a5", "needle": "ff5a2a", "gear": "7dffa0", "kmh": "eef2f4", "hub": "0a0c0e"}}
	soft = 0.60
	smooth = 0.80
	wheel_r = 0.190
	_shell("2c3238", "9aa3ac", 0.30)
	_around([[-0.62, -0.552, 14, -0.226, 0.022, -0.352, 1.2], [-0.42, -0.568, 2, -0.224, 0.022, -0.354, 1.2], [-0.25, -0.562, 0, -0.212, 0.040, -0.400, 1.1],
		[-0.14, -0.547, 0, -0.188, 0.062, -0.430, 1.0], [0.15, -0.547, 0, -0.186, 0.062, -0.430, 1.0], [0.26, -0.566, -4, -0.170, 0.036, -0.425, 1.0],
		[0.42, -0.560, -7, -0.162, 0.032, -0.422, 1.0], [0.57, -0.552, -7, -0.170, 0.028, -0.415, 1.0], [0.68, -0.572, 0, -0.216, 0.022, -0.380, 1.1], [0.95, -0.582, 0, -0.224, 0.022, -0.354, 1.2], [1.18, -0.570, -10, -0.224, 0.022, -0.352, 1.2]], {"fat": 1.8})
	_dashboard({"top": SLATE, "crest": "59626d", "edge": DEEP, "inside": DEEP, "trim": ALU, "pad": "5d6772", "piping": LIGHT, "seam": [GREEN, "39424b"], "knee": "333a42"})
	_cluster(ALU)
	# Mitte: drei Uhren, darunter Radio und zwei große Drehregler
	for i in 3:
		_dial(["Boost", "Oil", "Clock"][i], _on(0.330 + i * 0.091, -0.239), 0.036, ALU, 0.7)
	place = _on(0.374, -0.3165)
	_frame(Vector2(0.206, 0.057), 0.005, ALU)
	box(Vector3(0, 0, 0.002), Vector3(0.202, 0.053, 0.022), "1a1e22")
	screen_on("Radio", place, Vector2(0.192, 0.0530), 0.0138)
	for i in 2:
		place = _on(0.525, -0.3005 - i * 0.0405)
		_knob(0.0120, "39424b", "eef2f4", [-50.0, 20.0][i])
	# Links: eckiger Lüfter, Lichtknopf, zwei Wippen
	place = _on(-0.510, -0.306)
	_louvre(Vector2(0.130, 0.060), ALU, "39424b", 4)
	place = _on(-0.405, -0.304)
	_knob(0.0165, "39424b", "5fd35a00", 0.0)
	for i in 2:
		place = _on(-0.350 + i * 0.040, -0.304)
		_rocker(["ff8a1a00", "4cc9ff00"][i])
	# Beifahrer: Handschuhfach mit Kinderzeichnung (Elch und Sonne) unter Klebeband, Startnummer, Lüfter
	place = _on(1.205, -0.306)
	_louvre(Vector2(0.120, 0.056), ALU, "39424b", 4)
	_groove(0.74, 1.11, -0.262, -0.340, "14181b")
	place = _on(0.835, -0.300)
	box(Vector3(0, 0, 0.0015), Vector3(0.120, 0.066, 0.002), "f3f5f2", Vector3(0, 0, 4))
	for q: Array in [[Vector3(-0.006, -0.004, 0.003), Vector3(0.044, 0.018, 0.001), "8a5a34"], [Vector3(-0.022, -0.020, 0.003), Vector3(0.006, 0.018, 0.001), "8a5a34"], [Vector3(0.010, -0.020, 0.003), Vector3(0.006, 0.018, 0.001), "8a5a34"],
			[Vector3(-0.034, 0.010, 0.003), Vector3(0.018, 0.014, 0.001), "8a5a34"], [Vector3(-0.034, 0.022, 0.003), Vector3(0.036, 0.005, 0.001), "c99a5a"], [Vector3(0.042, 0.018, 0.003), Vector3(0.016, 0.016, 0.001), "ffc81e"], [Vector3(0.0, -0.030, 0.003), Vector3(0.110, 0.003, 0.001), "3fae5a"]]:
		box(q[0], q[1], q[2], Vector3(0, 0, 4))
	for e: float in [-1.0, 1.0]:
		box(Vector3(e * 0.056, 0.031, 0.0035), Vector3(0.026, 0.012, 0.001), "c9d3dc", Vector3(0, 0, -e * 32))
	place = _on(1.030, -0.300)
	box(Vector3(0, 0, 0.002), Vector3(0.100, 0.062, 0.004), "f7f7f2")
	screen_on("Badge", place, Vector2(0.080, 0.051), 0.006)
	# Auf dem Brett: Thermoskanne im Halter, Schneebürste an der Scheibe
	place = _ledge(0.620, 0.42)
	cylinder(Vector3(0, 0.012, 0), 0.046, 0.024, DEEP, Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.060, 0), 0.034, 0.110, GREEN, Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.086, 0), 0.0355, 0.010, ALU, Vector3.ZERO, 14)
	cylinder(Vector3(0, 0.126, 0), 0.029, 0.024, "d5dbe1", Vector3.ZERO, 14)
	place = Transform3D.IDENTITY
	rod(_on_top(0.80, 0.34).origin + Vector3(0, 0.014, 0), _on_top(1.14, 0.26).origin + Vector3(0, 0.014, 0), 0.010, "ff7a1a", 8)
	for i in 7:
		box(_on_top(1.00 + i * 0.022, 0.29).origin + Vector3(0, 0.030, 0), Vector3(0.016, 0.026, 0.020), "e8ecef")
	_defrost(-0.62, 0.52, 0.26, "14181b", "59626d")
	_doors(ALU, DEEP)
	_cage("e8ecef", "17171b", "y")
	_visor(0.62, 1.10, "8f99a5")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.24, 0.054), DEEP)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), GREEN, "262b31")
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.380, -0.50), 0.036, DEEP, 12)
	_moose(_ledge(0.250, 0.80).origin)
	add("Room")
	_tree(Vector3(0.45, 0.145, -0.555), GREEN)
	_wheel({"rim": "23282d", "thick": 0.0180, "spokes": [[180.0, 0.040], [0.0, 0.040], [270.0, 0.046]], "spoke": "39424b", "hub": "39424b", "hub_r": 0.046, "mark": "eef2f4"})
	_hands("3a2a20", "eef2f4", "2f6a48", {"stripe": "eef2f4", "knuckles": "2a1e17"})
	_glass(0.30)


## Tourenwagen: vom Familienkombi ist nur der Elch geblieben. Dunkles Flockbrett, grüner Käfig, Digitalanzeige mit
## Tastenblöcken, Schaltlampen, Alutafel
func _touren() -> void:
	const FELT := "20242a"
	const DEEP := "14171b"
	const GREEN := "2f8a55"
	const ALU := "9aa3ad"
	info = {"eye": Vector3(-0.35, 0.55, 0.12), "fov": 62.0, "badge": "58", "mirror": Vector3(0, 0.95, 2.45), "radio": "9fe8c0", "radio_face": "14171b",
		"dial": {"mark": "9fe8c0", "num": "9fe8c0", "face": "0c1210", "rim": "9aa3ad", "needle": "ff5a2a", "gear": "ffc81e", "kmh": "eef2f4", "hub": "0a0c0e"}}
	soft = 0.40
	smooth = 0.92
	wheel_r = 0.176
	wheel_at = Vector3(0, -0.336, -0.452)
	_shell("262b31", "39424b", 0.30)
	_around([[-0.62, -0.552, 14, -0.246, 0.020, -0.360, 0.6], [-0.30, -0.572, 0, -0.246, 0.022, -0.372, 0.6], [-0.235, -0.545, 0, -0.190, 0.060, -0.430, 0.6],
		[0.225, -0.548, 0, -0.190, 0.060, -0.430, 0.6], [0.270, -0.592, -9, -0.192, 0.022, -0.425, 0.6], [0.550, -0.545, -10, -0.192, 0.020, -0.420, 0.6],
		[0.605, -0.570, 0, -0.246, 0.020, -0.366, 0.6], [1.18, -0.570, -10, -0.246, 0.020, -0.360, 0.6]], {"fat": 1.2})
	_dashboard({"top": FELT, "crest": "2c3138", "edge": GREEN, "inside": DEEP, "trim": ALU, "pad": "262b31", "piping": GREEN, "seam": [GREEN, "1a1d22"], "knee": "1b1f24"})
	place = _on(0.0, -0.304)
	_frame(Vector2(0.276, 0.106), 0.005, ALU)
	screen_on("Lcd", place, Vector2(0.270, 0.099), 0.006)
	place = Transform3D(Basis.looking_at(Vector3(0, -0.166, -0.60).normalized()), Vector3(0, -0.166, -0.60))
	box(Vector3(0, 0, 0.001), Vector3(0.190, 0.024, 0.010), DEEP)
	screen_on("Shift", place, Vector2(0.180, 0.0197), 0.007)
	# Mitte: Ladedruck und Öl, darunter das Radio, rechts zwei Regler für Bremskraft und Mischung
	for i in 2:
		_dial(["Boost", "Oil"][i], _on(0.332 + i * 0.086, -0.2450), 0.029, ALU, 0.7)
	for i in 2:
		place = _on(0.512, -0.234 - i * 0.044)
		_knob(0.0140, "39424b", ["ffc81e", "ff5a2a"][i], [-30.0, 40.0][i])
	place = _on(0.390, -0.3110)
	_frame(Vector2(0.188, 0.049), 0.004, ALU)
	box(Vector3(0, 0, 0.002), Vector3(0.184, 0.046, 0.022), DEEP)
	screen_on("Radio", place, Vector2(0.168, 0.0463), 0.0138)
	# Links: Lüfter, Schalter für Scheinwerfer und Pumpe
	place = _on(-0.545, -0.3270)
	_vent(0.029, ALU, GREEN)
	place = _on(-0.425, -0.3330)
	_plate(Vector2(0.120, 0.042), ALU, "5a606a")
	var plate := place
	for i in 3:
		place = plate.translated_local(Vector3(-0.038 + i * 0.038, 0.0, 0.004))
		_toggle("ff5a2a" if i == 2 else "")
	# Beifahrer: Startnummer auf blankem Alu, Feuerlöscherknopf
	place = _on(0.90, -0.3240)
	box(Vector3(0, 0, 0.0025), Vector3(0.260, 0.070, 0.005), ALU)
	place = _on(0.85, -0.3240)
	box(Vector3(0, 0, 0.007), Vector3(0.096, 0.060, 0.002), "f7f7f2")
	screen_on("Badge", place, Vector2(0.076, 0.0485), 0.012)
	place = _on(0.985, -0.3240)
	cylinder(Vector3(0, 0, 0.012), 0.020, 0.014, "e8291c", Vector3(90, 0, 0), 14)
	place = _on(1.170, -0.3210)
	_vent(0.030, ALU, GREEN)
	_defrost(0.62, 1.16, 0.28, DEEP, "39424b")
	_doors(GREEN, DEEP, "bare")
	_cage(GREEN, "17171b", "x")
	_mirror(Vector3(0.45, 0.175, -0.55), Vector2(0.26, 0.050), DEEP)
	_codriver(Vector3(0.80, -0.365, -0.43), Vector3(-38, -28, 0), "e8ecef", GREEN)
	rod(Vector3(0, -0.43, -0.64), Vector3(0, -0.380, -0.50), 0.034, DEEP, 12)
	_moose(_ledge(0.700, 0.55).origin)
	add("Room")
	_tags(Vector3(0.45, 0.150, -0.555), "c9d3dc")
	_wheel({"rim": "1a1d21", "thick": 0.0180, "spokes": [[190.0, 0.036], [350.0, 0.036], [270.0, 0.034]], "spoke": "2c3138", "hub": GREEN, "hub_r": 0.034, "mark": "eef2f4", "pads": [[205.0, "ffc81e"], [335.0, "e8291c"]]})
	_hands("eef2f4", GREEN, "2c3138", {"knuckles": "b9c2cc", "stripe": GREEN})
	_glass(0.30)


## Elch als Wackelfigur: Der Kopf mit den Schaufeln (Knoten Nod) wackelt
func _moose(at: Vector3) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(-14))
	place = Transform3D(turn, at)
	box(Vector3(0, 0.032, -0.006), Vector3(0.034, 0.030, 0.054), "6a4428")
	for x: float in [-0.011, 0.011]:
		for z: float in [-0.026, 0.014]:
			box(Vector3(x, 0.010, z), Vector3(0.008, 0.022, 0.008), "4a2f1c")
	var rest := [vs, ns, cs]
	vs = PackedVector3Array()
	ns = PackedVector3Array()
	cs = PackedColorArray()
	place = Transform3D(turn, Vector3.ZERO)
	box(Vector3(0, 0.014, 0.012), Vector3(0.026, 0.026, 0.026), "6a4428")
	box(Vector3(0, 0.006, 0.034), Vector3(0.022, 0.019, 0.026), "8a5c38")
	box(Vector3(0, 0.010, 0.048), Vector3(0.016, 0.008, 0.003), "2a1a10")
	for s: float in [-1.0, 1.0]:
		box(Vector3(s * 0.009, 0.019, 0.0258), Vector3(0.006, 0.006, 0.002), "f7f7f2")
		box(Vector3(s * 0.009, 0.019, 0.0270), Vector3(0.003, 0.004, 0.001), "0d0c10")
		box(Vector3(s * 0.030, 0.034, 0.008), Vector3(0.036, 0.008, 0.016), "d8b27a", Vector3(0, 0, s * 18))
		for i in 3:
			box(Vector3(s * (0.024 + i * 0.012), 0.044 + i * 0.004, 0.008), Vector3(0.006, 0.014, 0.012), "d8b27a", Vector3(0, 0, s * 8))
	place = Transform3D.IDENTITY
	add("Nod", root_node, at + Vector3(0, 0.046, 0.022))
	vs = rest[0]
	ns = rest[1]
	cs = rest[2]
